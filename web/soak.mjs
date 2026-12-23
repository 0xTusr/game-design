// Plays every game to its real end, one after another, with eight computer players at full size. About half an hour, for the last check of a
// release or after a big change to the look: finds the pauses, errors and unknown shaders that only show up late in a game.
//   node web/soak.mjs [http://localhost:8787] [fast]     (start it with: sh tools/web.sh serve)
// fast: four times the speed, seven minutes. Good for errors and unknown shaders, not for pauses.
import { readFileSync } from "node:fs";
import { Tab, check, finish, score, sleep } from "./chrome.mjs";

const SITE = process.argv[2] || "http://localhost:8787";
const LOBBY = readFileSync(new URL("../game/scripts/lobby.gd", import.meta.url), "utf8");
const GAMES = [...LOBBY.split("GAME_PATHS")[1].split("]")[0].matchAll(/minigames\/(\w+)\.tscn/g)].length;
const before = `window.gaps = []; { let was = 0; const beat = (t) => { if (was && t - was > 80) gaps.push([window.party?.scene, window.party?.phase, Math.round(t - was)]); was = t; requestAnimationFrame(beat); }; requestAnimationFrame(beat); }`;
const tab = await Tab.open(`${SITE}/play/?args=--local,--bots=7,--demo,--mix,--report,--hurry${process.argv[3] === "fast" ? ",--fast" : ""}`, false, { width: 1920, height: 1080, before });
const seen = [];
let missed = 0, quiet = Date.now(), last = "";
async function report() {
	const shop = await tab.run("({ n: partyShop.count.missed, names: partyShop.missed, gaps: gaps.splice(0), heap: performance.memory.usedJSHeapSize / 1e6 })");
	console.log(`${last.padEnd(18)} pauses in play: ${shop.gaps.filter(([scene, phase]) => scene === last && phase === 1).map((g) => g[2]).join(" ") || "none"}   unknown ${shop.n - missed} ${shop.names.slice(missed).join(", ")}   memory ${shop.heap.toFixed(0)} MB`);
	missed = shop.n;
}
while (Date.now() - quiet < 180000) {
	await sleep(1000);
	const s = await tab.state();
	if (s.scene === last || (last && seen.length >= GAMES ? false : !(s.phase >= 0))) continue;
	if (last) await report();
	quiet = Date.now();
	if (seen.includes(s.scene) || !(s.phase >= 0)) break;
	last = s.scene;
	seen.push(last);
}
check(seen.length === GAMES, `every game was played to its end (${seen.length})`);
check(missed === 0, `no unknown shaders (${missed})`);
tab.fine("the whole party");
finish(score().failures ? 1 : 0);
