// How fast is the browser version? Numbers before and after a change, in a real Chrome without a window.
//   node web/measure.mjs [http://localhost:8787] load [megabits a second, 0 = no limit]
//   node web/measure.mjs [http://localhost:8787] play [game,game] [2560x1271] [aliens]
// GPU ms: from the first order to the last one done, so it also counts waiting; compare it, do not add it up.
// LEVEL=5 in front: always this level of the picture (Look.WEB_LEVELS), to compare. SLOW=4 in front: a processor four times slower, like an old laptop. WINDOW=1: in a real window on the screen.
// load: first visit, then two more in the same browser. play: every game for a few seconds, one at a time.
import { readFileSync } from "node:fs";
import { Tab, finish, sleep } from "./chrome.mjs";

const [SITE = "http://localhost:8787", WHAT = "load", ...MORE] = process.argv.slice(2);
const LOBBY = readFileSync(new URL("../game/scripts/lobby.gd", import.meta.url), "utf8");
const NAMES = [...LOBBY.split("GAME_PATHS")[1].split("]")[0].matchAll(/minigames\/(\w+)\.tscn/g)].map((m) => m[1]);
const PLAYING = 1;

// Counts what one picture costs. Runs before the page's own scripts.
const METER = `(() => {
	const m = window.meter = { shown: [], work: [], gpu: [], draws: [], programs: 0 };
	const G = WebGL2RenderingContext.prototype;
	let gl = null, timer = null, drew = 0, open = null;
	for (const name of ["drawElements", "drawArrays", "drawElementsInstanced", "drawArraysInstanced"]) {
		const real = G[name];
		G[name] = function (...a) { gl = this; drew++; return real.apply(this, a); };
	}
	const link = G.linkProgram; // those the page did not have ready (game/web/boot.js)
	G.linkProgram = function (p) { m.programs++; return link.call(this, p); };
	m.waited = () => (window.partyShop ? partyShop.count.missed + partyShop.count.late : m.programs);
	const asked = [];
	const raf = window.requestAnimationFrame.bind(window);
	window.requestAnimationFrame = (task) => raf((now) => {
		if (gl && timer === null) timer = gl.getExtension("EXT_disjoint_timer_query_webgl2") || false;
		if (timer && asked.length < 8) { open = gl.createQuery(); gl.beginQuery(timer.TIME_ELAPSED_EXT, open); }
		drew = 0;
		const from = performance.now();
		task(now);
		const took = performance.now() - from;
		if (open) { gl.endQuery(timer.TIME_ELAPSED_EXT); if (drew) asked.push(open); else gl.deleteQuery(open); open = null; }
		if (drew) { m.shown.push(from); m.work.push(took); m.draws.push(drew); }
		while (asked.length && gl.getQueryParameter(asked[0], gl.QUERY_RESULT_AVAILABLE)) {
			const q = asked.shift();
			if (!gl.getParameter(timer.GPU_DISJOINT_EXT)) m.gpu.push(gl.getQueryParameter(q, gl.QUERY_RESULT) / 1e6);
			gl.deleteQuery(q);
		}
	});
})();`;

const middle = (list) => [...list].sort((a, b) => a - b)[list.length >> 1] ?? 0;
const mean = (list) => list.reduce((a, b) => a + b, 0) / Math.max(list.length, 1);

async function load() {
	const line = Number(MORE[0] ?? 50);
	for (const visit of ["first visit", "second visit", "third visit"]) {
		const tab = await Tab.open(`${SITE}/play/`, false, { home: true, line });
		let started = 0;
		while (!started && Date.now() - tab.opened < 120000) {
			await sleep(50);
			if (await tab.run(`document.getElementById("wait")?.hidden === true`).catch(() => false)) started = Date.now() - tab.opened;
		}
		await sleep(500);
		console.log(`${visit.padEnd(13)} the menu after ${(started / 1000).toFixed(1)} s, downloaded ${(tab.bytes / 1e6).toFixed(1)} MB${line ? ` at ${line} Mbit/s` : ""}`);
		console.log(`              ${JSON.stringify(await tab.run("window.partyTimes || null"))} ${(tab.heavy || []).join(", ")}`);
		await sleep(12000); // Chrome keeps the finished engine only after it had time to build it
		console.log(`              then in the background until ${(tab.bytes / 1e6).toFixed(1)} MB`);
		if (tab.troubles.length) console.log("  errors:", tab.troubles.slice(0, 3).join(" | "));
		await tab.close(true);
	}
}

async function play() {
	const games = MORE[0] ? MORE[0].split(",") : NAMES;
	const [width, height] = (MORE[1] || "2560x1271").split("x").map(Number);
	const aliens = Number(MORE[2] || 8);
	const tab = await Tab.open(`${SITE}/play/?args=--local,--bots=${aliens - 1},--demo,--mix,--report,--hurry${process.env.LEVEL ? ",--level=" + process.env.LEVEL : ""}`, false, { width, height, before: METER });
	if (process.env.SLOW) await tab.do("Emulation.setCPUThrottlingRate", { rate: Number(process.env.SLOW) });
	console.log(`${width} x ${height}, ${aliens} aliens`);
	console.log("game               pictures/s  uneven  worst ms  start hitch  code ms   GPU ms  draws  shaders not ready");
	let before = null;
	// In any order (Shuffle All shuffles), and no further than the last game that was asked for: all of them take four minutes.
	const seen = new Set();
	while (games.some((game) => !seen.has(game))) {
		const begun = await tab.until((s) => s.phase >= 0 && NAMES.includes(s.scene) && s.scene !== before, 40);
		if (!begun || seen.has(begun.scene)) { console.log("no new game", JSON.stringify((await tab.state()).scene)); break; }
		const name = begun.scene;
		seen.add(name);
		await tab.until((s) => s.phase === PLAYING, 20);
		if (games.includes(name)) {
			const a = await tab.run("({ at: meter.shown.length, gpu: meter.gpu.length, programs: meter.waited() })");
			await sleep(6000);
			const r = await tab.run(`({ shown: meter.shown.slice(${a.at}), work: meter.work.slice(${a.at}), draws: meter.draws.slice(${a.at}), gpu: meter.gpu.slice(${a.gpu}), programs: meter.waited() - ${a.programs} })`);
			const gaps = r.shown.slice(1).map((t, i) => t - r.shown[i]);
			const usual = middle(gaps), later = gaps.filter((_, i) => r.shown[i] - r.shown[0] > 1500), early = gaps.filter((_, i) => r.shown[i] - r.shown[0] <= 1500);
			console.log(`${name.padEnd(18)} ${(1000 / mean(gaps)).toFixed(1).padStart(9)} ${(later.filter((g) => Math.abs(g - usual) > usual * 0.4).length / later.length * 100).toFixed(1).padStart(6)}% ${Math.max(...later).toFixed(0).padStart(8)} ${Math.max(...early).toFixed(0).padStart(11)} ${mean(r.work).toFixed(1).padStart(9)} ${mean(r.gpu).toFixed(1).padStart(8)} ${mean(r.draws).toFixed(0).padStart(6)} ${String(r.programs).padStart(6)}`);
		}
		before = name;
		if (games.every((game) => seen.has(game))) break;
		await tab.press("Tab");
		await tab.click("Skip this minigame");
	}
	if (tab.troubles.length) console.log("errors:", [...new Set(tab.troubles)].slice(0, 5).join(" | "));
}

try { await { load, play }[WHAT](); } catch (error) { console.log("FAIL ", error.message); finish(1); }
finish(0);
