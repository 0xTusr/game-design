// Drives a real Chrome without a window, for browser_test.mjs (does everything work?) and measure.mjs (how fast is it?).
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const CHROME = process.env.CHROME || ["C:/Program Files/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe", "/usr/bin/google-chrome"].find(existsSync);
export const PICTURES = fileURLToPath(new URL("./pictures/", import.meta.url));
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let failures = 0, passed = 0;
export const check = (ok, what) => { console.log(ok ? "PASS " : "FAIL ", what); ok ? passed++ : failures++; return ok; };
export const score = () => ({ failures, passed });
mkdirSync(PICTURES, { recursive: true });

const home = mkdtempSync(join(tmpdir(), "party-chrome-"));
// WINDOW=1: a real window on the screen, like a player has. Slower than without one, because then the pictures also have to get on the screen.
const SHOWN = !!process.env.WINDOW;
const chrome = spawn(CHROME, [...(SHOWN ? ["--start-maximized"] : ["--headless=new", "--window-size=1280,720"]), "--remote-debugging-port=0", `--user-data-dir=${home}`, "--no-first-run", "--mute-audio",
	"--disable-background-timer-throttling", "--disable-renderer-backgrounding",
	"--disable-backgrounding-occluded-windows", "--autoplay-policy=no-user-gesture-required", "about:blank"], { stdio: ["ignore", "ignore", "pipe"] });
process.on("exit", () => chrome.kill()); // also when a test breaks halfway
const stop = setTimeout(() => { console.log("FAIL  it took longer than an hour"); finish(1); }, 3600000);
export function finish(code) { clearTimeout(stop); chrome.kill(); setTimeout(() => { try { rmSync(home, { recursive: true, force: true }); } catch {} process.exit(code); }, 800); }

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
export const send = (method, params = {}, sessionId) => new Promise((done, bad) => {
	waiting.set(++last, (m) => (m.error ? bad(new Error(`${method}: ${m.error.message}`)) : done(m.result)));
	wire.send(JSON.stringify({ id: last, method, params, sessionId }));
});

const KEYS = { w: ["KeyW", 87], a: ["KeyA", 65], s: ["KeyS", 83], d: ["KeyD", 68], e: ["KeyE", 69], " ": ["Space", 32], Tab: ["Tab", 9], Escape: ["Escape", 27], Enter: ["Enter", 13] };
export class Tab {
	// options: width, height; context: the browser of an earlier tab, with its cache; before: a script that runs before the page's own.
	// home: the browser's own profile, that keeps files on the disk like somebody's real Chrome.
	static async open(url, phone = false, options = {}) {
		const tab = new Tab();
		tab.width = options.width || (phone ? 375 : 1280);
		tab.height = options.height || (phone ? 812 : 720);
		tab.bytes = 0;
		tab.troubles = [];
		tab.orders = []; // what the room server told this page
		tab.files = {};
		tab.context = options.home ? undefined : options.context || (await send("Target.createBrowserContext")).browserContextId; // its own cookies and storage, like another PC
		tab.target = (await send("Target.createTarget", { url: "about:blank", browserContextId: tab.context })).targetId;
		tab.session = (await send("Target.attachToTarget", { targetId: tab.target, flatten: true })).sessionId;
		tabs.set(tab.session, tab);
		for (const part of ["Page", "Runtime", "Log", "Network"]) await tab.do(`${part}.enable`);
		if (!SHOWN) await tab.do("Emulation.setDeviceMetricsOverride", { width: tab.width, height: tab.height, deviceScaleFactor: 1, mobile: phone });
		if (phone) await tab.do("Emulation.setTouchEmulationEnabled", { enabled: true });
		// A controller in somebody's hands at this PC would play along and press buttons in the test.
		await tab.do("Page.addScriptToEvaluateOnNewDocument", { source: `navigator.getGamepads = () => []; addEventListener("gamepadconnected", (e) => e.stopImmediatePropagation(), true);` });
		if (options.before) await tab.do("Page.addScriptToEvaluateOnNewDocument", { source: options.before });
		if (options.line) await tab.do("Network.emulateNetworkConditions", { offline: false, latency: 20, downloadThroughput: options.line * 125000, uploadThroughput: options.line * 125000 });
		tab.opened = Date.now();
		await tab.do("Page.navigate", { url });
		return tab;
	}
	do(method, params) { return send(method, params, this.session); }
	heard({ method, params }) {
		if (method === "Runtime.exceptionThrown") this.troubles.push(params.exceptionDetails.exception?.description || params.exceptionDetails.text);
		if (method === "Runtime.consoleAPICalled" && ["error", "assert"].includes(params.type)) this.troubles.push(params.args.map((a) => a.value ?? a.description).join(" "));
		if (method === "Network.webSocketFrameReceived" && params.response.opcode === 1) try { this.orders.push(JSON.parse(params.response.payloadData)); } catch {}
		if (method === "Network.responseReceived") this.files[params.requestId] = `${params.response.url.split("/").pop() || "/"}${params.response.fromDiskCache ? " (kept)" : ""}`;
		if (method === "Network.loadingFinished") {
			this.bytes += params.encodedDataLength;
			if (params.encodedDataLength > 200000) (this.heavy ||= []).push(`${this.files[params.requestId]} ${(params.encodedDataLength / 1e6).toFixed(1)}`);
		}
		if (method === "Log.entryAdded" && (params.entry.level === "error" || /WebGL|GL_/.test(params.entry.text) && !/GPU stall due to ReadPixels/.test(params.entry.text))) this.troubles.push(`${params.entry.text} ${params.entry.url || ""}`);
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
		if (SHOWN) [this.width, this.height] = await this.run("[innerWidth, innerHeight]"); // a real window is as big as it is, and may go full screen
		const [, x, y] = state.texts.find(([t, , , button]) => button && t.includes(text));
		const at = { x: (x * this.width) / state.window[0], y: (y * this.height) / state.window[1], button: "left", clickCount: 1 };
		await this.do("Input.dispatchMouseEvent", { ...at, type: "mouseMoved", button: "none" });
		await sleep(60);
		await this.do("Input.dispatchMouseEvent", { ...at, type: "mousePressed" });
		await sleep(80);
		await this.do("Input.dispatchMouseEvent", { ...at, type: "mouseReleased" });
	}
	/** One finger, in the game's own units: down, moved to, up. */
	async finger(kind, x, y) {
		const state = await this.state(), points = kind === "touchEnd" ? [] : [{ x: (x * this.width) / state.window[0], y: (y * this.height) / state.window[1] }];
		await this.do("Input.dispatchTouchEvent", { type: kind, touchPoints: points });
	}
	async tap(x, y) { await this.finger("touchStart", x, y); await sleep(90); await this.finger("touchEnd"); }
	async tapOn(text) {
		const state = await this.until((s) => s.texts.some(([t, , , button]) => button && t.includes(text)));
		if (!state) throw new Error(`nothing to tap: "${text}"`);
		const [, x, y] = state.texts.find(([t, , , button]) => button && t.includes(text));
		await this.tap(x, y);
	}
	key(key, down) { const [code, number] = KEYS[key]; return this.do("Input.dispatchKeyEvent", { type: down ? "rawKeyDown" : "keyUp", key, code, windowsVirtualKeyCode: number }); }
	async write(text) { // letter by letter, with the letter itself, for a box to type in
		for (const letter of text) {
			const how = { key: letter, code: letter === " " ? "Space" : `Key${letter.toUpperCase()}`, windowsVirtualKeyCode: letter.toUpperCase().charCodeAt(0) };
			await this.do("Input.dispatchKeyEvent", { ...how, type: "keyDown", text: letter }); await sleep(60);
			await this.do("Input.dispatchKeyEvent", { ...how, type: "keyUp" }); await sleep(20);
		}
	}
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
	async close(keep = false) { // keep: the next tab in this browser still has the cache
		tabs.delete(this.session);
		await (keep || !this.context ? send("Target.closeTarget", { targetId: this.target }) : send("Target.disposeBrowserContext", { browserContextId: this.context }));
	}
	fine(who) { check(this.troubles.length === 0, `${who}: no errors in the browser${this.troubles.length ? `: ${[...new Set(this.troubles)].slice(0, 4).join(" | ")}` : ""}`); }
}
