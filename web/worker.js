// The room server. A host opens a room and gets a code of four letters; friends join with that code.
// It only passes messages on: the host's game decides everything, exactly like in the Windows version.
//
//   /room/new    a host opens a room
//   /room/ABCD   a friend joins it
//
// Control messages are JSON text. Game messages are binary: one WebSocket message holds everything a
// game wants to say at that moment, because Cloudflare counts messages, not bytes.
//   to us:    [n u8][n x receiver u32][flags u8][length u16][bytes] ...   n = 0: everybody (a friend always reaches only the host)
//   from us:  [sender u32][flags u8][length u16][bytes] ...
// Numbers are little-endian. The same format is in game/scripts/room_peer.gd.

import { DurableObject } from "cloudflare:workers";

const LETTERS = "BCDFGHJKLMNPQRSTVWXZ"; // no vowels, so a code never spells a word
const CODE = /^[BCDFGHJKLMNPQRSTVWXZ]{4}$/;
const HOST = 1;
const MOST_SOCKETS = 10; // eight players, and two more that the host can tell the lobby is full
const MOST_BYTES = 64 * 1024;
const MOST_PER_SECOND = 200; // a game says at most 60 things a second
const LONGEST_MS = 8 * 60 * 60 * 1000;

export function randomCode() {
  const bytes = crypto.getRandomValues(new Uint32Array(4));
  return Array.from(bytes, (b) => LETTERS[b % LETTERS.length]).join("");
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname.startsWith("/play/packed/")) return packed(request, env);
    if (url.pathname.startsWith("/play/files/") || url.pathname.startsWith("/fonts/")) return forever(request, env);
    if (!url.pathname.startsWith("/room/")) return env.ASSETS.fetch(request);
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response("This address is for the game.", { status: 426 });
    }
    if (!originAllowed(request, url, env)) return new Response("Not from there.", { status: 403 });
    const wanted = url.pathname.slice("/room/".length).toUpperCase();
    if (wanted === "NEW") {
      for (let attempt = 0; attempt < 6; attempt++) {
        const answer = await visit(env, request, randomCode(), true);
        if (answer.status !== 409) return answer; // 409: that code is in use
      }
      return new Response("No free room.", { status: 503 });
    }
    if (!CODE.test(wanted)) return new Response("No such room.", { status: 404 });
    return visit(env, request, wanted, false);
  },
};

/** Files that never change may be kept for good. But never remember that one was missing: for a few seconds after an update it may just not
 *  be there yet, and a browser that keeps that answer could not play for a year. */
async function forever(request, env) {
  const file = await env.ASSETS.fetch(request);
  const headers = new Headers(file.headers);
  headers.set("Cache-Control", file.ok || file.status === 304 ? "public, max-age=31536000, immutable" : "no-store");
  return new Response(file.body, { status: file.status, headers });
}

/** The big files of the game are stored as brotli (web/pack.mjs). Say so, and the browser unpacks them itself, and may keep them for good:
 *  a file with other content gets another name. "no-transform": nobody on the way may unpack or repack them. */
async function packed(request, env) {
  const file = await env.ASSETS.fetch(request);
  if (file.status !== 200) return forever(request, env);
  const headers = new Headers(file.headers);
  headers.set("Content-Type", request.url.endsWith(".wasm") ? "application/wasm" : "application/octet-stream");
  headers.set("Content-Encoding", "br");
  headers.set("Cache-Control", "public, max-age=31536000, immutable, no-transform");
  return new Response(file.body, { headers, encodeBody: "manual" });
}

/** Browsers always say which site they are on. Programs (the Windows game) say nothing. */
export function originAllowed(request, url, env) {
  const origin = request.headers.get("Origin");
  if (!origin) return true;
  const more = (env.ALLOWED_ORIGINS || "").split(",").map((o) => o.trim()).filter(Boolean);
  try {
    return new URL(origin).host === url.host || more.includes(origin);
  } catch {
    return false;
  }
}

function visit(env, request, code, asHost) {
  const room = env.ROOMS.get(env.ROOMS.idFromName(code));
  const inside = new URL(request.url);
  inside.pathname = `/${code}/${asHost ? "host" : "friend"}`;
  inside.search = `?near=${request.cf?.colo || ""}`; // the data center this player came in at, only told to them, for their connection report
  return room.fetch(new Request(inside, request));
}

export class Room extends DurableObject {
  // Everything we must remember is attached to the sockets, so nothing is lost if Cloudflare moves us out of memory.
  counts = new Map();

  constructor(ctx, env) {
    super(ctx, env);
    // How far away is the room? Answered by Cloudflare itself, without waking us up.
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
  }

  async fetch(request) {
    const [, code, role] = new URL(request.url).pathname.split("/");
    const near = new URL(request.url).searchParams.get("near") || "";
    const host = this.hostSocket();
    if (role === "host" && this.ctx.getWebSockets().length > 0) return new Response("In use", { status: 409 });

    const [theirs, ours] = Object.values(new WebSocketPair());
    const answer = new Response(null, { status: 101, webSocket: theirs });
    if (role === "friend") {
      // A browser cannot read why a connection was refused, so let it in, say why, and close.
      const no = !host ? "no_room" : this.ctx.getWebSockets().length >= MOST_SOCKETS ? "full" : "";
      if (no) {
        ours.accept();
        ours.send(JSON.stringify({ t: "no", why: no }));
        ours.close(4004, no);
        return answer;
      }
    }
    const id = role === "host" ? HOST : this.freshId();
    this.ctx.acceptWebSocket(ours);
    ours.serializeAttachment({ id });
    if (role === "host") {
      await this.ctx.storage.setAlarm(Date.now() + LONGEST_MS);
      say(ours, { t: "open", id, code, near });
    } else {
      say(ours, { t: "in", id, code, near });
      say(host, { t: "join", id, who: await this.nameless(request, code) });
    }
    return answer;
  }

  /** So the host can stop someone who keeps guessing passwords, without learning anybody's address. */
  async nameless(request, code) {
    const text = `${code}:${this.ctx.id}:${request.headers.get("CF-Connecting-IP") || "?"}`;
    const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
    return Array.from(hash.slice(0, 6), (b) => b.toString(16).padStart(2, "0")).join("");
  }

  freshId() {
    const used = new Set(this.ctx.getWebSockets().map(idOf));
    for (;;) {
      const id = (crypto.getRandomValues(new Uint32Array(1))[0] & 0x7fffffff) >>> 0;
      if (id > HOST && !used.has(id)) return id;
    }
  }

  hostSocket() {
    return this.ctx.getWebSockets().find((ws) => idOf(ws) === HOST && ws.readyState === 1);
  }

  webSocketMessage(ws, message) {
    const from = idOf(ws);
    if (this.tooMuch(ws)) return this.drop(ws, 4008, "too_much");
    if (typeof message === "string") {
      if (message === "ping") return send(ws, "pong");
      if (from === HOST) this.hostSays(message);
      return;
    }
    if (message.byteLength > MOST_BYTES) return this.drop(ws, 1009, "too_big");
    const everybody = new Map(this.ctx.getWebSockets().map((s) => [idOf(s), s]));
    const letters = sort(message, from, [...everybody.keys()]);
    if (!letters) return this.drop(ws, 1003, "rubbish");
    for (const [to, bytes] of letters) send(everybody.get(to), bytes);
  }

  hostSays(text) {
    let order;
    try {
      order = JSON.parse(text);
    } catch {
      return;
    }
    if (order?.t !== "drop" || order.id === HOST) return;
    const ws = this.ctx.getWebSockets().find((s) => idOf(s) === order.id);
    if (ws) this.drop(ws, 4003, "removed");
  }

  tooMuch(ws) {
    const now = Date.now();
    const count = this.counts.get(ws) || { since: now, n: 0 };
    if (now - count.since >= 2000) Object.assign(count, { since: now, n: 0 });
    count.n++;
    this.counts.set(ws, count);
    return count.n > MOST_PER_SECOND * 2;
  }

  webSocketClose(ws, code) {
    this.left(ws);
    try {
      ws.close(code >= 3000 && code < 5000 ? code : 1000);
    } catch {}
  }

  webSocketError(ws) {
    this.left(ws);
  }

  drop(ws, code, why) {
    this.left(ws);
    say(ws, { t: "no", why }); // the game stops right here, hanging up can take a while
    try {
      ws.close(code, why);
    } catch {}
  }

  /** Tells the others, once. Without a host there is no game, so then the room is over. */
  left(ws) {
    const about = ws.deserializeAttachment();
    if (!about || about.gone) return;
    ws.serializeAttachment({ ...about, gone: true });
    this.counts.delete(ws);
    if (about.id !== HOST) {
      say(this.hostSocket(), { t: "gone", id: about.id });
      return;
    }
    for (const other of this.ctx.getWebSockets()) {
      if (other === ws) continue;
      say(other, { t: "over" });
      try {
        other.close(4001, "over");
      } catch {}
    }
    this.ctx.storage.deleteAlarm();
  }

  /** A room that somebody forgot to close. */
  alarm() {
    for (const ws of this.ctx.getWebSockets()) this.drop(ws, 4002, "too_long");
  }
}

function idOf(ws) {
  const about = ws.deserializeAttachment();
  return about && !about.gone ? about.id : 0;
}

function say(ws, what) {
  if (ws) send(ws, JSON.stringify(what));
}

function send(ws, data) {
  try {
    ws?.send(data);
  } catch {} // it is closing; webSocketClose tells the others
}

/** Sorts one bundle into a bundle per receiver: Map(id -> bytes), or null when it is rubbish. */
export function sort(buffer, from, present) {
  const view = new DataView(buffer);
  const all = new Uint8Array(buffer);
  const parts = new Map();
  const friends = present.filter((id) => id > HOST);
  let at = 0;
  while (at < buffer.byteLength) {
    const n = view.getUint8(at);
    const head = at + 1 + 4 * n;
    if (head + 3 > buffer.byteLength) return null;
    const size = 3 + view.getUint16(head + 1, true);
    if (head + size > buffer.byteLength) return null;
    let to = from === HOST ? friends : [HOST];
    if (from === HOST && n > 0) {
      const named = new Set();
      for (let i = 0; i < n; i++) named.add(view.getUint32(at + 1 + 4 * i, true));
      to = friends.filter((id) => named.has(id));
    }
    const part = all.subarray(head, head + size);
    for (const id of to) {
      if (!parts.has(id)) parts.set(id, []);
      parts.get(id).push(part);
    }
    at = head + size;
  }
  const result = new Map();
  for (const [id, list] of parts) {
    if (!present.includes(id)) continue;
    const out = new Uint8Array(list.reduce((sum, p) => sum + 4 + p.length, 0));
    const write = new DataView(out.buffer);
    let end = 0;
    for (const p of list) {
      write.setUint32(end, from, true);
      out.set(p, end + 4);
      end += 4 + p.length;
    }
    result.set(id, out);
  }
  return result;
}
