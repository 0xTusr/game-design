// Writes down every program the game builds on the graphics card, so the page can build them beforehand (game/web/boot.js, "Workshop").
//   sh tools/web.sh shaders      about twelve minutes, with `sh tools/web.sh serve` running. Do it after every change to a look, a map or a shader.
//   sh tools/web.sh shaders shelf_scramble      keeps the list and adds what three more rounds of one game show (chance decides what stands where).
//                                               Only when nothing else changed since the last full one.
// Result: web/shaders.json.br. Forgotten? Nothing breaks, but the first visit gets slow again; web/browser_test.mjs says so.
import { writeFileSync, readFileSync } from "node:fs";
import { brotliCompressSync, brotliDecompressSync, constants as z } from "node:zlib";
import { Tab, finish, sleep } from "./chrome.mjs";

const SITE = process.argv[2] || "http://localhost:8787";
const LOBBY = readFileSync(new URL("../game/scripts/lobby.gd", import.meta.url), "utf8");
const GAMES = [...LOBBY.split("GAME_PATHS")[1].split("]")[0].matchAll(/minigames\/(\w+)\.tscn/g)].length;
// Up here, so that a mistake shows now and not after a quarter of an hour. A folder checked out by Windows has other line ends.
const BOOT = readFileSync(new URL("../game/web/boot.js", import.meta.url), "utf8").replaceAll("\r\n", "\n");
const fingerprint = new Function(`${BOOT.match(/function fingerprint[\s\S]*?\n}\n/)[0]}; return fingerprint;`)();
const found = new Map();
const MORE = process.argv[3] || "";
if (MORE) {
	const old = JSON.parse(brotliDecompressSync(readFileSync(new URL("./shaders.json.br", import.meta.url))));
	const full = (pieces) => { const all = []; for (let i = 0; i < pieces.length; i += 2) for (let n = 0; n < pieces[i + 1]; n++) all.push(old.lines[pieces[i] + n]); return all.join("\n"); };
	for (const [v, f, p, o, s, facts] of old.programs) {
		const one = { vertex: full(old.texts[v]), fragment: full(old.texts[f]), places: old.places[p], outputs: old.outputs[o], facts: old.facts[facts], scenes: Object.fromEntries(old.scenes[s].map((name) => [name, 1])) };
		found.set(JSON.stringify([one.vertex, one.fragment, one.places, one.outputs]), one);
	}
}

let told = 0;
/** Takes along what this page built, and in which scenes it was used. Only at the end of a page: a program goes on being used. */
async function take(tab, first = "?") { // first: the scene before the game started to report
	const count = await tab.run("partyRecord.length"), before = found.size;
	for (let i = 0; i < count; i += 40) for (const p of await tab.run(`partyRecord.slice(${i}, ${i + 40})`)) {
		const key = JSON.stringify([p.vertex, p.fragment, p.places, p.outputs]);
		if (!found.has(key)) found.set(key, { ...p, scenes: {} });
		for (const scene in p.scenes) found.get(key).scenes[scene === "?" ? first : scene] = 1;
	}
	console.log(`${found.size - before} new of ${count} (${Math.round(performance.now() / 1000 - told)} s)`);
	told = performance.now() / 1000;
	await tab.close();
}
const open = (args, how) => Tab.open(`${SITE}/play/?args=${args},--name=Mia`, false, { width: 1600, height: 900, before: "window.partyRecord = [];", ...how });

async function again() {
	for (let round = 0; round < 3; round++) {
		const tab = await open("--local,--bots=7,--demo,--mix,--report,--hurry,--everything,--fast,--level=4");
		let s = await tab.until((s) => s.phase === 1, 90);
		for (let n = 0; s && s.scene !== MORE; n++) {
			if (n > GAMES) throw new Error(`no game called ${MORE}`);
			const was = s.scene;
			await tab.press("Tab"); await tab.click("Skip this minigame");
			s = await tab.until((s) => s.phase === 1 && s.scene !== was, 60);
		}
		await tab.until((s) => s.scene !== MORE, 150);
		await take(tab);
	}
}

async function everything() {
	// The menu and its pages, on the best and on a low level of the picture.
	for (const level of [5, 4, 1]) {
		const tab = await open(`--report,--level=${level}`);
		await tab.see("Single Player", 90);
		await sleep(2500);
		for (const button of ["Options", "Back"]) { await tab.click(button); await sleep(700); }
		await take(tab, "menu");
	}
	// One game to its end, with the explanation before it and the results after it.
	const whole = await open("--local,--bots=3,--report,--everything");
	await whole.until((s) => s.scene === "lobby", 90);
	await whole.press("Tab"); await sleep(400); await whole.click("Everybody to the minigames"); await sleep(500);
	await whole.walk(56.3, -1.7);
	await whole.until((s) => s.phase === 3, 25);
	await sleep(2500);
	await whole.press(" "); await whole.until((s) => s.phase === 1, 20);
	await whole.until((s) => s.phase === 2, 100); await sleep(2500);
	await take(whole);
	// Lobby, then all games with eight aliens, each to its real end but four times as fast: some shaders only show up late, for example
	// high up in Shelf Scramble, where other lights reach.
	const lobby = await open("--local,--bots=7,--report,--everything");
	await lobby.until((s) => s.scene === "lobby", 90); await sleep(9000); // --everything shows each room for a moment (web_report.gd)
	await take(lobby);
	{
		const tab = await open("--local,--bots=7,--demo,--mix,--report,--hurry,--everything,--fast,--level=4");
		let last = "";
		for (let n = 0; n < GAMES; n++) {
			const s = await tab.until((s) => s.phase === 1 && s.scene !== last, 150);
			if (!s) throw new Error(`stuck after ${last}`);
			last = s.scene;
		}
		await tab.until((s) => s.scene !== last, 150);
		await take(tab);
	}
	// The board to its end: cat, gadgets, all rockets.
	const board = await open("--board,--bots=7,--demo,--no-minigames,--rounds=4,--report,--everything,--fast,--level=4");
	await board.until((s) => s.scene === "big_little_house" && s.phase === 1, 90);
	await board.until((s) => s.phase === 2, 150); await sleep(2500);
	await take(board);
	// The big board, turn by turn: items, the shop, the slide, events, awards.
	const big = await open("--board,--big,--bots=7,--demo,--no-minigames,--rounds=4,--report,--everything,--fast,--level=4");
	await big.until((s) => s.scene === "great_bedroom" && s.phase === 1, 90);
	await big.until((s) => s.phase === 2, 240); await sleep(2500);
	await take(big);
}

try { await (MORE ? again() : everything()); } catch (error) { console.log("FAIL ", error.message); finish(1); await sleep(5000); }

// Most programs share nearly all of their text, so: a list of all lines once, and each text as stretches of that list.
const lines = [], where = new Map(), texts = [], known = new Map(), pool = () => { const list = [], at = new Map(); return { list, put: (v) => { const k = JSON.stringify(v); if (!at.has(k)) { at.set(k, list.length); list.push(v); } return at.get(k); } }; };
const facts = pool(), places = pool(), outputs = pool(), scenes = pool();
const keys = [];
function text(source) {
	if (known.has(source)) return known.get(source);
	const pieces = [];
	for (const line of source.split("\n")) {
		if (!where.has(line)) { where.set(line, lines.length); lines.push(line); }
		const n = where.get(line), at = pieces.length - 2;
		if (at >= 0 && pieces[at] + pieces[at + 1] === n) pieces[at + 1]++; else pieces.push(n, 1);
	}
	texts.push(pieces); keys.push(fingerprint(source)); known.set(source, texts.length - 1);
	return texts.length - 1;
}
const order = [...found.values()].sort((a, b) => ("menu" in b.scenes) - ("menu" in a.scenes) || Object.keys(b.scenes).length - Object.keys(a.scenes).length);
const programs = order.map((p) => [text(p.vertex), text(p.fragment), places.put(p.places), outputs.put(p.outputs), scenes.put(Object.keys(p.scenes).filter((s) => s !== "?").sort()), facts.put(p.facts)]);
const json = JSON.stringify({ lines, texts, keys, places: places.list, outputs: outputs.list, scenes: scenes.list, facts: facts.list, programs });
const small = brotliCompressSync(Buffer.from(json), { params: { [z.BROTLI_PARAM_QUALITY]: 11, [z.BROTLI_PARAM_LGWIN]: 24 } });
writeFileSync(new URL("./shaders.json.br", import.meta.url), small);
console.log(`${programs.length} programs (${order.filter((p) => "menu" in p.scenes).length} for the menu, ${order.filter((p) => !Object.keys(p.scenes).length).length} never drawn with), ${(json.length / 1e6).toFixed(1)} MB, packed ${(small.length / 1024).toFixed(0)} KB`);
finish(0);
