// Plays the browser version in a real Chrome without a window, with real clicks and keys. About two and a half minutes.
//   node web/browser_test.mjs [http://localhost:8787] [online|games|page]    (start it with: sh tools/web.sh serve)
// Pictures of everything end up in web/pictures/: look at them before a release.
// Against the real website (https://...): the page, the start of the game, and a host with a friend in one room. The rest works on this PC only.
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const SITE = (process.argv[2] || "http://localhost:8787").replace(/\/$/, "");
const ONLY = process.argv[3] || "";
const HERE = /\/\/(localhost|127\.0\.0\.1)/.test(SITE);
const CHROME = process.env.CHROME || ["C:/Program Files/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe", "/usr/bin/google-chrome"].find(existsSync);
const PICTURES = fileURLToPath(new URL("./pictures/", import.meta.url));
// The list of the game itself, so a new minigame is tested without changing anything here.
const LOBBY = readFileSync(new URL("../game/scripts/lobby.gd", import.meta.url), "utf8");
const NAMES = [...LOBBY.split("GAME_PATHS")[1].split("]")[0].matchAll(/minigames\/(\w+)\.tscn/g)].map((m) => m[1]);
const GAMES = NAMES.length;
const [PLAYING, GUIDE] = [1, 3]; // Minigame.Phase
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let failures = 0, passed = 0;
const check = (ok, what) => { console.log(ok ? "PASS " : "FAIL ", what); ok ? passed++ : failures++; return ok; };
mkdirSync(PICTURES, { recursive: true });

const home = mkdtempSync(join(tmpdir(), "party-chrome-"));
const chrome = spawn(CHROME, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${home}`, "--no-first-run", "--mute-audio",
	"--window-size=1280,720", "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
	"--disable-backgrounding-occluded-windows", "--autoplay-policy=no-user-gesture-required", "about:blank"], { stdio: ["ignore", "ignore", "pipe"] });
const stop = setTimeout(() => { console.log("FAIL  it took longer than six minutes"); finish(1); }, 360000);
function finish(code) { clearTimeout(stop); chrome.kill(); setTimeout(() => { try { rmSync(home, { recursive: true, force: true }); } catch {} process.exit(code); }, 800); }

const address = await new Promise((done) => {
	let said = "";
	chrome.stderr.on("data", (part) => { said += part; const hit = said.match(/ws:\/\/\S+/); if (hit) done(hit[0]); });
});
const wire = new WebSocket(address);
await new Promise((r) => (wire.onopen = r));
const waiting = new Map(), tabs = new Map();
let last = 0;
wire.onmessage = ({ data }) => {
	const m = JSON.parse(data);
	if (m.id) { waiting.get(m.id)?.(m); waiting.delete(m.id); } else tabs.get(m.sessionId)?.heard(m);
};
const send = (method, params = {}, sessionId) => new Promise((done, bad) => {
	waiting.set(++last, (m) => (m.error ? bad(new Error(`${method}: ${m.error.message}`)) : done(m.result)));
	wire.send(JSON.stringify({ id: last, method, params, sessionId }));
});

const KEYS = { w: ["KeyW", 87], a: ["KeyA", 65], s: ["KeyS", 83], d: ["KeyD", 68], " ": ["Space", 32], Tab: ["Tab", 9] };
class Tab {
	static async open(url, phone = false) {
		const tab = new Tab();
		tab.troubles = [];
		tab.orders = []; // what the room server told this page
		tab.context = (await send("Target.createBrowserContext")).browserContextId; // its own cookies and storage, like another PC
		tab.target = (await send("Target.createTarget", { url: "about:blank", browserContextId: tab.context })).targetId;
		tab.session = (await send("Target.attachToTarget", { targetId: tab.target, flatten: true })).sessionId;
		tabs.set(tab.session, tab);
		for (const part of ["Page", "Runtime", "Log", "Network"]) await tab.do(`${part}.enable`);
		await tab.do("Emulation.setDeviceMetricsOverride", { width: phone ? 375 : 1280, height: phone ? 812 : 720, deviceScaleFactor: 1, mobile: phone });
		if (phone) await tab.do("Emulation.setTouchEmulationEnabled", { enabled: true });
		// A controller in somebody's hands at this PC would play along and press buttons in the test.
		await tab.do("Page.addScriptToEvaluateOnNewDocument", { source: `navigator.getGamepads = () => []; addEventListener("gamepadconnected", (e) => e.stopImmediatePropagation(), true);` });
		await tab.do("Page.navigate", { url });
		return tab;
	}
	do(method, params) { return send(method, params, this.session); }
	heard({ method, params }) {
		if (method === "Runtime.exceptionThrown") this.troubles.push(params.exceptionDetails.exception?.description || params.exceptionDetails.text);
		if (method === "Runtime.consoleAPICalled" && ["error", "assert"].includes(params.type)) this.troubles.push(params.args.map((a) => a.value ?? a.description).join(" "));
		if (method === "Network.webSocketFrameReceived" && params.response.opcode === 1) try { this.orders.push(JSON.parse(params.response.payloadData)); } catch {}
		if (method === "Log.entryAdded" && params.entry.level === "error") this.troubles.push(`${params.entry.text} ${params.entry.url || ""}`);
	}
	async run(code) {
		const answer = await this.do("Runtime.evaluate", { expression: code, awaitPromise: true, returnByValue: true });
		if (answer.exceptionDetails) throw new Error(answer.exceptionDetails.exception?.description || answer.exceptionDetails.text);
		return answer.result.value;
	}
	async state() { return (await this.run("window.party")) || { scene: "", texts: [], aliens: {} }; }
	async until(test, seconds = 15) {
		for (const end = Date.now() + seconds * 1000; Date.now() < end; await sleep(100)) { const s = await this.state(); if (test(s)) return s; }
		return null;
	}
	says(state, text) { return state.texts.find(([t]) => t && t.includes(text)); }
	see(text, seconds) { return this.until((s) => this.says(s, text), seconds); }
	async click(text) {
		const state = await this.until((s) => s.texts.some(([t, , , button]) => button && t.includes(text)));
		if (!state) throw new Error(`no button "${text}" in ${JSON.stringify((await this.state()).texts.map((t) => t[0]))}`);
		const [, x, y] = state.texts.find(([t, , , button]) => button && t.includes(text));
		const at = { x: (x * 1280) / state.window[0], y: (y * 720) / state.window[1], button: "left", clickCount: 1 };
		await this.do("Input.dispatchMouseEvent", { ...at, type: "mouseMoved", button: "none" });
		await sleep(60);
		await this.do("Input.dispatchMouseEvent", { ...at, type: "mousePressed" });
		await sleep(80);
		await this.do("Input.dispatchMouseEvent", { ...at, type: "mouseReleased" });
	}
	key(key, down) { const [code, number] = KEYS[key]; return this.do("Input.dispatchKeyEvent", { type: down ? "rawKeyDown" : "keyUp", key, code, windowsVirtualKeyCode: number }); }
	async press(key, ms = 90) { await this.key(key, true); await sleep(ms); await this.key(key, false); }
	// Walks our own alien to a place on the floor, like a person: looks where it is, holds the keys that lead there.
	async walk(x, z, near = 0.7, seconds = 12) {
		const held = new Set();
		const hold = async (key, on) => { if (on !== held.has(key)) { on ? held.add(key) : held.delete(key); await this.key(key, on); } };
		let there = false;
		for (const end = Date.now() + seconds * 1000; Date.now() < end && !there; await sleep(30)) {
			const s = await this.state(), me = s.aliens?.[s.seat];
			if (!me) continue;
			const [dx, dz] = [x - me[0], z - me[1]];
			there = Math.hypot(dx, dz) < near;
			await hold("d", !there && dx > 0.3); await hold("a", !there && dx < -0.3);
			await hold("s", !there && dz > 0.3); await hold("w", !there && dz < -0.3);
		}
		for (const key of [...held]) await hold(key, false);
		return there;
	}
	async picture(name) { writeFileSync(join(PICTURES, `${name}.jpg`), Buffer.from((await this.do("Page.captureScreenshot", { format: "jpeg", quality: 80 })).data, "base64")); }
	async close() { tabs.delete(this.session); await send("Target.disposeBrowserContext", { browserContextId: this.context }); }
	fine(who) { check(this.troubles.length === 0, `${who}: no errors in the browser${this.troubles.length ? `: ${[...new Set(this.troubles)].slice(0, 4).join(" | ")}` : ""}`); }
}

async function page() {
	const desk = await Tab.open(`${SITE}/`), phone = await Tab.open(`${SITE}/`, true);
	await sleep(2500);
	for (const [tab, name] of [[desk, "desktop"], [phone, "phone"]]) {
		const facts = await tab.run(`(async () => {
			document.querySelectorAll("img").forEach((i) => (i.loading = "eager"));
			await Promise.all([...document.images].map((i) => i.decode().catch(() => {})));
			return { broken: [...document.images].filter((i) => !i.naturalWidth).map((i) => i.src), wide: document.documentElement.scrollWidth - innerWidth,
				games: document.querySelectorAll(".games li").length, play: document.querySelector("a.button").href, zip: document.querySelector(".download").href,
				hint: !document.getElementById("phone").hidden };
		})()`);
		check(facts.broken.length === 0 && facts.wide <= 0, `page on a ${name}: every picture loads, nothing sticks out`);
		if (name === "desktop") {
			check(facts.games === GAMES, `the page shows all ${GAMES} games (${facts.games})`);
			check(facts.play === `${SITE}/play/`, "the big button leads to the game");
			check(facts.zip.startsWith("https://github.com/0xTusr/game-design/releases/"), "the other button leads to the Windows game");
		} else check(facts.hint, "a phone is told to use a computer");
		await tab.picture(`page-${name}`);
		// GitHub limits how often its list of versions may be asked; the button then leads to its page.
		tab.troubles = tab.troubles.filter((t) => !t.includes("api.github.com"));
		tab.fine(`page on a ${name}`);
		await tab.close();
	}
}

async function live() { // the real website: does the game start there at all?
	const tab = await Tab.open(`${SITE}/play/`);
	let started = false;
	for (let i = 0; i < 90 && !started; i++) { await sleep(500); started = await tab.run(`document.getElementById("wait")?.hidden === true`); }
	check(started, "the game loads and starts");
	await sleep(3000);
	await tab.picture("live-1-menu");
	// No report from the game here, so we click where the buttons are and listen to what the room server says.
	const click = async (x, y) => { for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) { await tab.do("Input.dispatchMouseEvent", { type, x, y, button: type === "mouseMoved" ? "none" : "left", clickCount: 1 }); await sleep(80); } };
	const heard = async (who, t) => { for (let i = 0; i < 80; i++) { const o = who.orders.find((o) => o.t === t); if (o) return o; await sleep(500); } return null; };
	await click(330, 464); // Play online with friends
	await sleep(1500);
	await click(330, 329); // Host
	const room = await heard(tab, "open");
	if (check(room, `a real room opens (${room?.code})`)) {
		const friend = await Tab.open(`${SITE}/play/?room=${room.code}`);
		check(await heard(friend, "in") && await heard(tab, "join"), "a friend with the link comes in");
		await sleep(12000); // longer than the host waits for the password check
		check(!tab.orders.some((o) => o.t === "gone") && !friend.orders.some((o) => o.t === "no" || o.t === "over") && await friend.run("window.partyOnline === true"), "and stays");
		await tab.picture("live-2-host"); await friend.picture("live-3-friend");
		friend.fine("live friend");
		await friend.close();
	}
	tab.fine("live game");
	await tab.close();
}

async function online() {
	const host = await Tab.open(`${SITE}/play/?args=--report`);
	check(await host.see("Play online", 40), "the menu opens");
	await host.picture("online-1-menu");
	await host.click("Play online");
	await host.click("Host");
	const lobby = await host.until((s) => s.scene === "lobby" && s.code && host.says(s, s.code), 20);
	if (!check(lobby, `the host gets a room code and sees it (${lobby?.code})`)) return host.close();
	const link = `${SITE}/play/?room=${lobby.code}&args=--report`;
	let friend = await Tab.open(link);
	check(await friend.until((s) => s.scene === "lobby" && s.players === 2, 40), "a friend with the link lands in the same lobby");
	await sleep(500);
	await friend.walk(1.5, 3.5);
	await sleep(700);
	const [a, b] = [await host.state(), await friend.state()];
	const apart = Math.max(...Object.keys(a.aliens).map((seat) => Math.hypot(a.aliens[seat][0] - (b.aliens[seat]?.[0] ?? 99), a.aliens[seat][1] - (b.aliens[seat]?.[1] ?? 99))));
	check(apart < 0.4, `both see everybody in the same place (${apart.toFixed(2)} apart at most)`);
	await host.picture("online-2-lobby");
	await Promise.all([host.walk(-0.8, 0), friend.walk(0.8, 0)]);
	const [h1, f1] = await Promise.all([host, friend].map((t) => t.until((s) => s.phase === GUIDE, 25)));
	check(h1 && f1 && h1.scene === f1.scene, `together on the pad: the how-to-play screen on both (${h1?.scene})`);
	await sleep(1500);
	await friend.picture("online-3-how-to-play");
	await host.press(" "); await friend.press(" ");
	const [h2, f2] = await Promise.all([host, friend].map((t) => t.until((s) => s.phase === PLAYING, 20)));
	check(h2 && f2 && h2.scene === f2.scene, "both ready: the game starts on both");
	await Promise.all([host.press("d", 700), friend.press("a", 700)]);
	await sleep(1000);
	await host.picture("online-4-host"); await friend.picture("online-4-friend");
	await host.press("Tab");
	await host.click("Back to the lobby");
	const [h3, f3] = await Promise.all([host, friend].map((t) => t.until((s) => s.scene === "lobby", 20)));
	check(h3 && f3, "the host brings both back to the lobby");
	friend.fine("friend");
	await friend.close();
	check(await host.until((s) => s.players === 1, 20), "a friend who closes the tab is gone for the host");
	friend = await Tab.open(link);
	check(await friend.until((s) => s.scene === "lobby" && s.players === 2, 40), "the friend comes back with the same link");
	host.fine("host");
	await host.close();
	const alone = await friend.until((s) => s.scene === "menu", 25);
	check(alone, "the host closes the tab: the friend is back in the menu");
	await sleep(400);
	await friend.picture("online-5-host-gone");
	friend.fine("friend, second time");
	await friend.close();
	const lost = await Tab.open(link);
	check(await lost.until((s) => s.scene === "menu" && s.texts.some(([t]) => /no room|not found|does not exist|closed/i.test(t || "")), 40), "a link to a closed room says so");
	await lost.picture("online-6-old-link");
	await lost.close();
}

// All games with eight aliens, the heaviest the game gets. One at a time: side by side they slow each other down.
async function games() {
	const tab = await Tab.open(`${SITE}/play/?args=--local,--bots=7,--demo,--mix,--report,--hurry`);
	const seen = [], slow = [];
	let before = await tab.until((s) => s.phase >= 0, 40);
	while (before && !seen.includes(before.scene)) {
		const now = await tab.until((s) => s.phase === PLAYING, 20);
		if (!now) { check(false, `${before.scene} starts`); break; }
		seen.push(now.scene);
		await sleep(2000);
		const then = await tab.state();
		const rate = (then.frames - now.frames) / (then.seconds - now.seconds);
		if (rate < 45) slow.push(`${now.scene} ${rate.toFixed(0)}`);
		await tab.picture(`game-${String(seen.length).padStart(2, "0")}-${now.scene}`);
		if (seen.length === GAMES) break;
		await tab.press("Tab");
		await tab.click("Skip this minigame");
		before = await tab.until((s) => s.phase >= 0 && s.scene !== now.scene, 20);
	}
	check(seen.join() === NAMES.join(), `all ${GAMES} games start and run (${seen.length})`);
	check(slow.length === 0, `every game runs at 45 frames a second or more with eight aliens${slow.length ? `; too slow: ${slow.join(", ")}` : ""}`);
	tab.fine("all games");
	await tab.close();
}

try {
	const parts = { page, online, games, live };
	const wanted = ONLY ? [ONLY] : HERE ? ["page", "online", "games"] : ["page", "live"];
	for (const part of wanted) await parts[part]();
} catch (error) { check(false, `the test itself: ${error.message}`); }
console.log(failures ? `BROWSER: ${failures} FAILED` : `BROWSER: ALL PASSED (${passed} checks). Look at web/pictures/ too.`);
finish(failures ? 1 : 0);
