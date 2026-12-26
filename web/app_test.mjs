// The app for phones and the browser version together in one room, both ways round. No window, about a minute and a half.
//   node web/app_test.mjs [http://localhost:8787]        (start it with: sh tools/web.sh serve; build first when the version changed)
// The app is the game from this folder with --phone; it is played with a pretend finger, like on the phone itself.
import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { Tab, check, finish, score, sleep } from "./chrome.mjs";

const SITE = (process.argv[2] || "http://localhost:8787").replace(/\/$/, "");
const GODOT = process.env.GODOT || "D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe";
const GAME = new URL("../game", import.meta.url).pathname.replace(/^\/(\w:)/, "$1");
const [PLAYING, GUIDE] = [1, 3]; // Minigame.Phase

class App {
	constructor(name) {
		this.folder = mkdtempSync(join(tmpdir(), "party-app-"));
		this.file = join(this.folder, "state.json").replaceAll("\\", "/");
		this.said = "";
		this.run = spawn(GODOT, ["--headless", "--path", GAME, "--resolution", "1560x720", "--", "--phone", `--name=${name}`, `--room-server=${SITE.replace("http", "ws").replace("localhost", "127.0.0.1")}`, `--report=${this.file}`]);
		for (const way of [this.run.stdout, this.run.stderr]) way.on("data", (text) => (this.said += text));
	}
	state() { try { return JSON.parse(readFileSync(this.file, "utf8")); } catch { return { scene: "", texts: [], aliens: {}, thumbs: {} }; } }
	async until(test, seconds = 15) {
		for (const end = Date.now() + seconds * 1000; Date.now() < end; await sleep(100)) { const now = this.state(); if (test(now)) return now; }
		return null;
	}
	async order(what) {
		for (let i = 0; i < 100 && existsSync(this.file + ".do"); i++) await sleep(20);
		writeFileSync(this.file + ".some", JSON.stringify(what)); renameSync(this.file + ".some", this.file + ".do");
		for (let i = 0; i < 100 && existsSync(this.file + ".do"); i++) await sleep(20);
	}
	async tap(x, y) { await this.order({ kind: "down", x, y }); await this.order({ kind: "up", x, y }); }
	async tapOn(text, seconds = 10) {
		const found = await this.until((s) => s.texts.some(([t]) => t.includes(text)), seconds);
		if (!check(found, `the app shows "${text}"`)) return;
		await sleep(250); // a page that just opened still moves
		const [, x, y] = this.state().texts.find(([t]) => t.includes(text)) || found.texts.find(([t]) => t.includes(text));
		await this.tap(x, y);
	}
	async thumb(dx, dy, ms) {
		await this.order({ kind: "down", x: 260, y: 520 }); await this.order({ kind: "move", x: 260 + dx, y: 520 + dy });
		await sleep(ms); await this.order({ kind: "up", x: 260 + dx, y: 520 + dy });
	}
	fine() {
		const bad = this.said.split("\n").filter((line) => /SCRIPT ERROR|Parse Error/.test(line));
		check(bad.length === 0, `no script errors in the app ${bad.slice(0, 3).join(" | ")}`);
	}
	async close() { this.run.kill(); await sleep(500); rmSync(this.folder, { recursive: true, force: true }); }
}

const apart = (a, b) => Math.max(...Object.keys(a.aliens).map((seat) => Math.hypot(a.aliens[seat][0] - (b.aliens[seat]?.[0] ?? 99), a.aliens[seat][1] - (b.aliens[seat]?.[1] ?? 99))));

async function together(app, tab, host) {
	await app.until((s) => s.scene === "lobby" && s.players === 2 && s.thumbs.jump, 15);
	const seat = app.state().seat, from = app.state().aliens[seat];
	await app.thumb(110, 0, 900); await sleep(900);
	const there = app.state();
	check(there.aliens[seat][0] - from[0] > 1.5, `a thumb walks in the app (${from} to ${there.aliens[seat]})`);
	check(apart(there, await tab.state()) < 0.4, `both see everybody in the same place (${apart(there, await tab.state()).toFixed(2)} apart)`);
	if (host !== app) return;
	await app.order({ kind: "back" });
	await app.tapOn("Choose games"); await app.tapOn("Play only this one");
	const guide = await Promise.all([app, tab].map((one) => one.until((s) => s.phase === GUIDE, 30)));
	check(guide[0] && guide[1] && guide[0].scene === guide[1].scene, `the same game on both (${guide[0]?.scene}, ${guide[1]?.scene})`);
	await sleep(1500);
	await app.tapOn("ready"); await tab.press(" ");
	const play = await Promise.all([app, tab].map((one) => one.until((s) => s.phase === PLAYING, 25)));
	check(play[0] && play[1], "and it starts on both");
	await Promise.all([app.thumb(0, -110, 500), tab.press("s", 500)]); await sleep(700);
	check(apart(app.state(), await tab.state()) < 0.8, `in the game too (${apart(app.state(), await tab.state()).toFixed(2)} apart)`);
}

async function appHosts() {
	const app = new App("Appy");
	await app.tapOn("Multiplayer", 40);
	const lobby = await app.until((s) => s.scene === "lobby" && s.code, 25);
	if (check(lobby, `the app opens a room (${lobby?.code})`)) {
		const tab = await Tab.open(`${SITE}/play/?room=${lobby.code}&args=--report,--name=Webby`);
		if (check(await tab.until((s) => s.scene === "lobby" && s.players === 2, 60), "a friend in the browser comes in with the link")) await together(app, tab, app);
		tab.fine("browser friend"); await tab.close();
	}
	app.fine(); await app.close();
}

async function browserHosts() {
	const tab = await Tab.open(`${SITE}/play/?args=--report,--name=Webby`);
	check(await tab.see("Multiplayer", 60), "the browser is there");
	await tab.click("Multiplayer");
	const lobby = await tab.until((s) => s.scene === "lobby" && s.code, 25);
	const app = new App("Appy");
	if (check(lobby, `the browser opens a room (${lobby?.code})`) && check(await app.until((s) => s.texts.some(([t]) => t.includes("Join")), 40), "the app is there")) {
		const [, x, y] = app.state().texts.find(([t]) => t.includes("Join"));
		await app.tap(x - 260, y); // the box beside it
		await app.order({ kind: "letters", text: lobby.code });
		await sleep(300); await app.tap(x, y);
		if (check(await app.until((s) => s.scene === "lobby" && s.players === 2, 25), "the app comes in with the four letters")) await together(app, tab, tab);
	}
	tab.fine("browser host"); app.fine(); await app.close(); await tab.close();
}

try { await Promise.all([appHosts(), browserHosts()]); }
catch (error) { check(false, `the test itself: ${error.message}`); }
const { failures, passed } = score();
console.log(failures ? `APP AND BROWSER: ${failures} FAILED` : `APP AND BROWSER: ALL PASSED (${passed} checks)`);
finish(failures ? 1 : 0);
