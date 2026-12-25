// Checks the room server: node web/test.mjs [ws://127.0.0.1:8787]   (start it with: sh tools/web.sh serve)
import { createRequire } from "node:module";
const from = process.env.WRANGLER_HOME || "D:/tools/wrangler/";
const WebSocket = createRequire(from)("ws");
const SERVER = process.argv[2] || "ws://127.0.0.1:8787";
let failures = 0;
const check = (ok, what) => { console.log(ok ? "PASS " : "FAIL ", what); if (!ok) failures++; };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

class Player {
	constructor(room, options = {}) {
		this.orders = []; this.letters = []; this.closed = null; this.status = 101;
		this.ws = new WebSocket(`${SERVER}/room/${room}`, options);
		this.ws.on("message", (data, binary) => binary ? this.letters.push(...open(data)) : String(data) === "pong" ? (this.pong = true) : this.orders.push(JSON.parse(data)));
		this.ws.on("close", (code) => (this.closed = code));
		this.ws.on("unexpected-response", (_q, answer) => { this.status = answer.statusCode; this.closed = -1; });
		this.ws.on("error", () => {});
	}
	async until(test, ms = 4000) { for (const end = Date.now() + ms; Date.now() < end; await sleep(5)) if (test(this)) return true; return false; }
	order(t) { return this.orders.find((o) => o.t === t); }
	async in() { await this.until(() => this.order("in") || this.order("open") || this.closed); return this; }
	say(to, text, flags = 2) { this.ws.send(pack(to, text, flags)); }
}
function pack(to, text, flags = 2) {
	const body = Buffer.from(text), head = Buffer.alloc(1 + 4 * to.length + 3);
	head.writeUInt8(to.length, 0);
	to.forEach((id, i) => head.writeUInt32LE(id, 1 + 4 * i));
	head.writeUInt8(flags, 1 + 4 * to.length);
	head.writeUInt16LE(body.length, 2 + 4 * to.length);
	return Buffer.concat([head, body]);
}
function open(data) {
	const all = [];
	for (let at = 0; at < data.length;) {
		const size = data.readUInt16LE(at + 5);
		all.push({ from: data.readUInt32LE(at), flags: data[at + 4], text: data.subarray(at + 7, at + 7 + size).toString() });
		at += 7 + size;
	}
	return all;
}
const heard = (p, text) => p.until(() => p.letters.some((l) => l.text === text));

const host = await new Player("new").in();
const code = host.order("open")?.code;
check(/^[B-DF-HJ-NP-TV-Z]{4}$/.test(code || ""), `a host gets a code of four letters (${code})`);
const a = await new Player(code).in(), b = await new Player(code.toLowerCase()).in();
const [ia, ib] = [a.order("in")?.id, b.order("in")?.id];
check(ia > 1 && ib > 1 && ia !== ib, "two friends join, small letters work too, both get an own number");
await host.until(() => host.orders.filter((o) => o.t === "join").length === 2);
a.ws.send("ping");
check(await a.until(() => a.pong) && !host.orders.some((o) => o.t === "ping"), "the room answers how far away it is, without bothering anybody");
const marks = host.orders.filter((o) => o.t === "join");
check(marks[0]?.id === ia && marks[1]?.id === ib && /^[0-9a-f]{12}$/.test(marks[0].who), "the host hears who came, with a mark and no address");
a.say([], "from a");
check(await heard(host, "from a") && host.letters[0].from === ia, "a friend reaches the host, under its own number");
host.ws.send(Buffer.concat([pack([ia], "only a", 5), pack([ia, ib], "both"), pack([], "all")]));
check(await heard(a, "all") && await heard(b, "all"), "the host reaches everybody");
check(a.letters.map((l) => l.text).join() === "only a,both,all" && b.letters.map((l) => l.text).join() === "both,all", "each gets exactly what is meant for them, in order");
check(a.letters[0].from === 1 && a.letters[0].flags === 5, "the kind of message survives");
a.say([ib], "psst");
check(await heard(host, "psst") && !b.letters.some((l) => l.text === "psst"), "friends cannot reach each other");
a.ws.send(JSON.stringify({ t: "drop", id: ib }));
await sleep(150);
check(b.closed === null, "a friend cannot throw anybody out");
host.ws.send("not json"); host.ws.send("null"); host.ws.send(JSON.stringify({ t: "drop", id: ib }));
check(await b.until(() => b.order("no")?.why === "removed" && b.ws.readyState >= 2), "the host can");

const lost = await new Player("BBBB").in();
await lost.until(() => lost.closed);
check(lost.order("no")?.why === "no_room", "a wrong code says so");
for (const bad of ["BAD!", "AEIO", "BCDFG", ""]) {
	const p = new Player(bad); await p.until(() => p.closed);
	check(p.status === 404, `"${bad}" is not a code`);
}
const thief = new Player("new", { origin: "https://evil.example" }); await thief.until(() => thief.closed);
check(thief.status === 403, "another website cannot use our server");
const own = await new Player("new", { origin: SERVER.replace("ws", "http") }).in();
check(own.order("open"), "our own website can"); own.ws.close();
const itch = await new Player("new", { origin: "https://html-classic.itch.zone" }).in();
check(itch.order("open"), "our game on itch.io can"); itch.ws.close();

for (const [what, bytes] of [["half a message", Buffer.from([1, 2, 3])], ["a lying length", Buffer.from([0, 2, 255, 255, 1])], ["200 receivers and nothing else", Buffer.from([200])], ["70 kB", Buffer.alloc(70000)]]) {
	const p = await new Player(code).in(); p.ws.send(bytes);
	check(await p.until(() => p.closed), `${what}: put out`);
}
const noisy = await new Player(code).in();
for (let i = 0; i < 1000 && noisy.ws.readyState === 1; i++) noisy.say([], "x");
check(await noisy.until(() => noisy.closed === 4008), "far too many messages: put out");
check(host.closed === null && a.closed === null, "none of that hurt the others");

const crowd = [];
for (let i = 0; i < 12; i++) crowd.push(await new Player(code).in());
await sleep(200);
check(crowd.filter((p) => p.order("in")).length === 8 && crowd.at(-1).order("no")?.why === "full", "ten people fit, after that it says full");
crowd[0].ws.terminate();
check(await host.until(() => host.orders.some((o) => o.t === "gone" && o.id === crowd[0].order("in").id)), "a friend who vanishes is reported");
const began = Date.now();
host.say([ia], "ping"); await heard(a, "ping");
console.log(`      one way through the server on this PC: ${Date.now() - began} ms`);
host.ws.terminate();
check(await a.until(() => a.closed === 4001) && a.order("over"), "the host vanishes: everybody is told, the room closes");
const late = await new Player(code).in(); await late.until(() => late.closed);
check(late.order("no")?.why === "no_room", "and the code no longer works");
console.log(failures ? `${failures} FAILED` : "ALL PASSED");
process.exit(failures ? 1 : 0);
