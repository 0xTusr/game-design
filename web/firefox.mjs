// Does the game start in Firefox too, and how fast? node web/firefox.mjs [http://localhost:8787]   (about 40 s, no window)
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const SITE = (process.argv[2] || "http://localhost:8787").replace(/\/$/, ""), HERE = /localhost|127\.0\.0\.1/.test(SITE);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const home = mkdtempSync(join(tmpdir(), "party-firefox-"));
// Firefox takes brotli only from https; the real website is, this PC is not.
writeFileSync(join(home, "user.js"), `user_pref("network.http.accept-encoding", "gzip, deflate, br");\nuser_pref("media.volume_scale", "0.0");\n`);
const fox = spawn(process.env.FIREFOX || "C:/Program Files/Mozilla Firefox/firefox.exe", ["--headless", "--no-remote", "--profile", home, "--remote-debugging-port=0", "--width", "1600", "--height", "900"], { stdio: ["ignore", "ignore", "pipe"] });
let code = 1;
const address = await new Promise((done, bad) => { let said = ""; fox.stderr.on("data", (d) => { said += d; const hit = said.match(/WebDriver BiDi listening on (ws:\S+)/); if (hit) done(hit[1]); }); setTimeout(() => bad(new Error("Firefox did not answer")), 30000); });
try {
	const wire = new WebSocket(`${address}/session`); await new Promise((r) => (wire.onopen = r));
	const waiting = new Map(), troubles = []; let last = 0;
	wire.onmessage = ({ data }) => { const m = JSON.parse(data); if (m.id) { waiting.get(m.id)(m); waiting.delete(m.id); } else if (m.method === "log.entryAdded" && m.params.level === "error") troubles.push(m.params.text); };
	const send = (method, params) => new Promise((done, bad) => { waiting.set(++last, (m) => (m.type === "error" ? bad(new Error(m.message)) : done(m.result))); wire.send(JSON.stringify({ id: last, method, params })); });
	await send("session.new", { capabilities: {} });
	await send("session.subscribe", { events: ["log.entryAdded"] });
	const { context } = await send("browsingContext.create", { type: "tab" });
	const run = async (expression) => JSON.parse((await send("script.evaluate", { expression: `JSON.stringify(${expression})`, target: { context }, awaitPromise: true })).result.value ?? "null");
	await send("browsingContext.setViewport", { context, viewport: { width: 1600, height: 900 } });
	for (const visit of ["first visit", "second visit"]) {
		const from = Date.now();
		await send("browsingContext.navigate", { context, url: `${SITE}/play/${HERE ? "?args=--local,--bots=3,--demo,--mix,--report,--hurry" : ""}`, wait: "none" });
		await sleep(500);
		while (Date.now() - from < 90000 && !(await run(`document.getElementById("wait")?.hidden === true`).catch(() => false))) await sleep(100);
		console.log(visit, "started after", ((Date.now() - from) / 1000).toFixed(1), "s", JSON.stringify(await run("window.partyTimes")), JSON.stringify(await run("partyShop.count")), (await run("partyCard()")));
		await sleep(9000);
		const a = await run("window.party || null"); await sleep(4000); const b = await run("window.party || null");
		if (a && b) console.log("  ", b.scene, ((b.frames - a.frames) / (b.seconds - a.seconds)).toFixed(0), "pictures a second", JSON.stringify(await run("partyRhythm")));
	}
	const { data } = await send("browsingContext.captureScreenshot", { context });
	writeFileSync(new URL("./pictures/firefox.png", import.meta.url), Buffer.from(data, "base64"));
	console.log(troubles.length ? `FAIL  errors: ${[...new Set(troubles)].slice(0, 5).join(" | ")}` : "PASS  no errors in Firefox");
	code = troubles.length ? 1 : 0;
} catch (error) { console.log("FAIL ", error.message); }
fox.kill(); await sleep(1500);
try { rmSync(home, { recursive: true, force: true }); } catch {}
process.exit(code);
