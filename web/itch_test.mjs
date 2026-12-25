// Does the game for itch.io work inside a frame of another website? node web/itch_test.mjs <folder made by itch.mjs, for http://localhost:8787>
// sh tools/web.sh serve must run, with ITCH=1 in front. A small server here does what itch.io does: other address, files ending in .br, a frame.
import { createServer } from "node:http";
import { existsSync, readFileSync } from "node:fs";
import { extname, join } from "node:path";
import { Tab, check, finish, score, sleep } from "./chrome.mjs";
const KINDS = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".json": "application/json", ".webp": "image/webp", ".png": "image/png", ".woff2": "font/woff2" };
const FOLDER = process.argv[2];
const serve = (port, answer) => createServer(answer).listen(port, "127.0.0.1");
serve(8790, (ask, reply) => {
	const path = decodeURIComponent(new URL(ask.url, "http://x").pathname).slice(1), file = join(FOLDER, path);
	if (!path || path.includes("..") || path.endsWith("/") || !existsSync(file)) return reply.writeHead(403).end();
	const packed = path.endsWith(".br");
	reply.writeHead(200, { "Content-Type": KINDS[extname(packed ? path.slice(0, -3) : path)] || "application/octet-stream", ...(packed ? { "Content-Encoding": "br" } : {}) }).end(readFileSync(file));
});
serve(8791, (_ask, reply) => reply.writeHead(200, { "Content-Type": "text/html" }).end(`<body style="margin:0"><iframe allow="autoplay; fullscreen *; gamepad *" allowfullscreen style="border:0;width:1280px;height:720px" src="http://127.0.0.1:8790/index.html?args=--report"></iframe>`));

// The game itself, on the address it will have there.
const host = await Tab.open("http://127.0.0.1:8790/index.html?args=--report");
check(await host.see("Single Player", 60), "the menu opens on another address");
await host.click("Multiplayer");
const lobby = await host.until((s) => s.scene === "lobby" && s.code, 20);
check(lobby, `it opens a room on our website (${lobby?.code})`);
if (lobby) {
	await sleep(500); await host.press("Enter");
	const friend = await Tab.open(`http://localhost:8787/play/?room=${lobby.code}&args=--report`);
	check(await friend.until((s) => s.scene === "lobby" && s.players === 2, 40), "a friend with the link is in the same room, from our own website");
	check(await friend.until((s) => s.straight === 1, 20), "and they find a straight line");
	friend.fine("friend"); await friend.close();
}
await host.picture("itch-1-lobby");
host.fine("game");
await host.close();
const frame = await Tab.open("http://127.0.0.1:8791/");
await sleep(20000);
await frame.picture("itch-2-frame");
frame.fine("in a frame");
await frame.close();
const { failures } = score();
console.log(failures ? `ITCH: ${failures} FAILED` : "ITCH: ALL PASSED");
finish(failures ? 1 : 0);
