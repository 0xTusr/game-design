// Plays the browser version in a real Chrome without a window, with real clicks and keys. About two and a half minutes.
//   node web/browser_test.mjs [http://localhost:8787] [online|phone|screen|games|page|found|lazy]    (start it with: sh tools/web.sh serve)
// Pictures of everything end up in web/pictures/: look at them before a release.
// Against the real website (https://...): the page, the start of the game, and a host with a friend in one room. The rest works on this PC only.
import { readFileSync, readdirSync, rmSync } from "node:fs";
import { PICTURES, Tab, check, finish, score, sleep } from "./chrome.mjs";

const SITE = (process.argv[2] || "http://localhost:8787").replace(/\/$/, "");
const ONLY = process.argv[3] || "";
const HERE = /\/\/(localhost|127\.0\.0\.1)/.test(SITE);
// The list of the game itself, so a new minigame is tested without changing anything here.
const LOBBY = readFileSync(new URL("../game/scripts/lobby.gd", import.meta.url), "utf8");
const NAMES = [...LOBBY.split("GAME_PATHS")[1].split("]")[0].matchAll(/minigames\/(\w+)\.tscn/g)].map((m) => m[1]);
const GAMES = NAMES.length;
const [PLAYING, GUIDE] = [1, 3]; // Minigame.Phase

async function page() {
	const desk = await Tab.open(`${SITE}/`), phone = await Tab.open(`${SITE}/`, true);
	await sleep(2500);
	for (const [tab, name] of [[desk, "desktop"], [phone, "phone"]]) {
		const facts = await tab.run(`(async () => {
			document.querySelectorAll("img").forEach((i) => (i.loading = "eager"));
			await Promise.all([...document.images].map((i) => i.decode().catch(() => {})));
			return { broken: [...document.images].filter((i) => !i.naturalWidth).map((i) => i.src), wide: document.documentElement.scrollWidth - innerWidth,
				games: document.querySelectorAll(".games li").length, play: document.querySelector("a.button").href, zip: document.querySelector(".download").href, mac: document.querySelector(".download-mac").href,
				hint: !document.getElementById("phone").hidden };
		})()`);
		check(facts.broken.length === 0 && facts.wide <= 0, `page on a ${name}: every picture loads, nothing sticks out`);
		if (name === "desktop") {
			check(facts.games === GAMES, `the page shows all ${GAMES} games (${facts.games})`);
			check(facts.play === `${SITE}/play/`, "the big button leads to the game");
			check(facts.zip.startsWith("https://github.com/0xTusr/game-design/releases/"), "the other button leads to the Windows game");
			check(facts.mac.startsWith("https://github.com/0xTusr/game-design/releases/") && (facts.mac.includes("-Mac-") || facts.mac.endsWith("/latest")), "the third button leads to the Mac game");
		} else check(facts.hint, "a phone is told how to hold it");
		await tab.picture(`page-${name}`);
		// GitHub limits how often its list of versions may be asked; the button then leads to its page.
		tab.troubles = tab.troubles.filter((t) => !t.includes("api.github.com"));
		tab.fine(`page on a ${name}`);
		await tab.close();
	}
}

/** What a chat shows when somebody sends the link, and what search engines read. */
async function found() {
	const text = async (path) => { const answer = await fetch(SITE + path); return answer.ok ? answer.text() : ""; };
	const [home, play, robots, map] = await Promise.all(["/", "/play/", "/robots.txt", "/sitemap.xml"].map(text));
	check(![home, play, robots, map].some((t) => !t || /%[A-Z]+%/.test(t)), "start page, game, robots.txt and sitemap.xml are there and filled in");
	for (const [name, html] of [["the start page", home], ["an invite", play]]) {
		const tag = (key) => new RegExp(`<meta (?:property|name)="${key}" content="([^"]+)"`).exec(html)?.[1] || "";
		const address = tag("og:image"), answer = await fetch(SITE + address.replace(/^https:\/\/[^/]+/, "")), bytes = Buffer.from(await answer.arrayBuffer());
		check(tag("og:title") && tag("og:description") && tag("twitter:card") === "summary_large_image" && answer.headers.get("content-type") === "image/jpeg" && bytes.length < 300e3,
			`${name} has a preview for chats, with a picture under 300 KB (${Math.round(bytes.length / 1024)} KB)`);
	}
	const facts = JSON.parse(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/.exec(home)[1]);
	check(facts["@graph"].length === 3, "the facts for search engines can be read");
	const pages = [...map.matchAll(/<loc>https?:\/\/[^/]+(\/[^<]*)<\/loc>/g)].map((m) => m[1]).filter((path) => path !== "/");
	const more = await Promise.all(pages.map(text));
	check(pages.length >= 3 && more.every((html, i) => html.includes(`rel="canonical" href="`) && html.includes(`${pages[i]}">`) && !/%[A-Z]+%/.test(html) && JSON.parse(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/.exec(html)[1])["@graph"].length),
		`the ${pages.length} pages behind it are there, with their facts`);
	const links = new Set([home, ...more].flatMap((html, i) => [...html.matchAll(/(?:href|src)="(?!https?:|#)([^"#]+)/g)].map((m) => new URL(m[1], `${SITE}${["/", ...pages][i]}`).pathname)));
	const dead = (await Promise.all([...links].map(async (path) => ((await fetch(SITE + path)).ok ? "" : path)))).filter(Boolean);
	check(!dead.length, `no link or picture of ours leads nowhere (${links.size} looked at) ${dead.join(" ")}`);
	check((home + more[0]).match(/<h3>/g).length > 0 && (more[0].match(/<li id=/g) || []).length === GAMES, `the page with the rules has all ${GAMES} minigames`);
	const numbers = [...(home + play + more.join("")).matchAll(/(\d+)(?:&nbsp;| )(?:\w+ )?minigames/g)].map((m) => +m[1]);
	check(numbers.length > 4 && numbers.every((n) => n === GAMES), `every text says ${GAMES} minigames`);
	check((await fetch(`${SITE}/not-here`)).status === 404, "a wrong address says so");
	const kept = async (path) => (await fetch(SITE + path)).headers.get("cache-control") || "";
	const boot = /src="(files\/boot-[^"]+)"/.exec(play)[1];
	check((await kept(`/play/${boot}`)).includes("immutable") && (await kept("/fonts/fredoka.woff2")).includes("immutable"), "browsers keep the game's files for good");
	const missing = await Promise.all(["/play/files/none.js", "/play/packed/none.bin", "/fonts/none.woff2"].map(kept));
	check(missing.every((rule) => rule === "no-store"), "but never remember that a file was missing");
}

/** Chrome says "Page Unresponsive" when a click gets no answer for 15 seconds (a phone: 5). So nothing may keep the page busy that long in one go. */
async function answers(tab) {
	const longest = await tab.run(`new Promise((done) => { new PerformanceObserver((list) => done(Math.max(...list.getEntries().map((e) => e.duration)))).observe({ type: "longtask", buffered: true }); setTimeout(() => done(0), 500); })`);
	check(longest < 5000, `the page goes on answering while it loads (longest silence ${(longest / 1000).toFixed(1)} s)`);
}

async function live() { // the real website: does the game start there at all?
	const tab = await Tab.open(`${SITE}/play/`);
	let started = false;
	for (let i = 0; i < 90 && !started; i++) { await sleep(500); started = await tab.run(`document.getElementById("wait")?.hidden === true`); }
	check(started, "the game loads and starts");
	await answers(tab);
	await sleep(3000);
	await tab.picture("live-1-menu");
	// No report from the game here, so we click where the buttons are and listen to what the room server says.
	const click = async (x, y) => { for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) { await tab.do("Input.dispatchMouseEvent", { type, x, y, button: type === "mouseMoved" ? "none" : "left", clickCount: 1 }); await sleep(80); } };
	const heard = async (who, t) => { for (let i = 0; i < 80; i++) { const o = who.orders.find((o) => o.t === t); if (o) return o; await sleep(500); } return null; };
	await click(302, 468); // Multiplayer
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
	check(await host.see("Single Player", 40), "the menu opens");
	await answers(host);
	await host.picture("online-1-menu");
	await host.click("Multiplayer");
	const lobby = await host.until((s) => s.scene === "lobby" && s.code && host.says(s, s.code), 20);
	if (!check(lobby, `the host gets a room code and sees it (${lobby?.code})`)) return host.close();
	const named = async (tab, name) => { // the first time, the lobby asks; there is a funny name in the box already
		if (!check(await tab.see("What is your name?", 10), "somebody without a name is asked for it")) return;
		await tab.write(name); await sleep(300); await tab.press("Enter"); await sleep(300);
	};
	await named(host, "Wasd Qe");
	const link = `${SITE}/play/?room=${lobby.code}&args=--report`;
	let friend = await Tab.open(link);
	check(await friend.until((s) => s.scene === "lobby" && s.players === 2, 40), "a friend with the link lands in the same lobby");
	const mine = async () => { const s = await friend.state(); return JSON.stringify(s.aliens[s.seat]); };
	let before = "";
	for (let turn = 0; turn < 20; turn++) { // it drops in from above: wait until it stands still
		const now = await mine();
		if (now && now === before) break;
		before = now; await sleep(500);
	}
	await friend.picture("online-1b-name");
	await named(friend, "Sad Dawe");
	const after = await mine();
	check(after === before, `typing a name moves nobody (${before} and ${after})`);
	check(await host.until((s) => ["Sad Dawe", "Wasd Qe"].every((name) => s.texts.some(([t]) => t.includes(name))), 5), "both names stand in the host's lobby");
	await friend.walk(1.5, 4.5);
	await sleep(700);
	const [a, b] = [await host.state(), await friend.state()];
	const apart = Math.max(...Object.keys(a.aliens).map((seat) => Math.hypot(a.aliens[seat][0] - (b.aliens[seat]?.[0] ?? 99), a.aliens[seat][1] - (b.aliens[seat]?.[1] ?? 99))));
	check(apart < 0.4, `both see everybody in the same place (${apart.toFixed(2)} apart at most)`);
	await host.picture("online-2-lobby");
	await through(friend, -8.2, -2.4);
	check((await friend.state()).aliens[1][0] > 30 && (await host.until((s) => s.aliens[1][0] > 30, 5)), "the friend walks through the door of the minigames");
	await friend.picture("online-2b-minigames");
	await menu(host, "Everybody to the minigames");
	check(await host.until((s) => s.aliens[0][0] > 30, 5), "the host calls everybody there");
	await Promise.all([host.walk(55.5, -1.7), friend.walk(57.1, -1.7)]);
	const [h1, f1] = await Promise.all([host, friend].map((t) => t.until((s) => s.phase === GUIDE, 25)));
	check(h1 && f1 && h1.scene === f1.scene, `together in the ring: the how-to-play screen on both (${h1?.scene})`);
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
	friend = await Tab.open(link, false, { before: "window.lines = []; const Real = RTCPeerConnection; window.RTCPeerConnection = class extends Real { constructor(...a) { super(...a); lines.push(this); } };" });
	check(await friend.until((s) => s.scene === "lobby" && s.players === 2, 40), "the friend comes back with the same link");
	const both = await Promise.all([host, friend].map((t) => t.until((s) => s.straight === 1, 20)));
	check(both[0] && both[1], "host and friend find a straight line past the room server");
	await friend.press("Enter"); await sleep(4000);  // the page waits for a key before it lets them walk
	const { trip: straight, aliens: { 1: from } } = await friend.state(); // everybody is in the room of the minigames now
	await friend.run("lines.forEach((line) => line.close())");
	check(await friend.until((s) => s.straight === 0, 5), "the line is cut");
	await friend.walk(from[0] - 2.5, from[1] + 0.5); await sleep(1500);
	const [h4, f4] = [await host.state(), await friend.state()];
	check(Math.hypot(h4.aliens[1][0] - f4.aliens[1][0], h4.aliens[1][1] - f4.aliens[1][1]) < 0.4 && from[0] - h4.aliens[1][0] > 1, `without it they play on through the room (from ${from} to ${h4.aliens[1]}, the friend sees ${f4.aliens[1]}; ${straight} ms to the host and back before, ${f4.trip} ms now)`);
	await ready(host, "host");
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

/** A phone held sideways: only a finger, from the first page to a game. */
async function phone() {
	const tab = await Tab.open(`${SITE}/play/?args=--report`, true, { width: 844, height: 390 });
	check(await tab.see("Single Player", 60), "a phone loads the game");
	check(await tab.run("partyPhone === true"), "and is known as one");
	await tab.picture("phone-1-menu");
	await tab.tapOn("Single Player");
	const lobby = await tab.until((s) => s.scene === "lobby" && s.aliens[0] && s.thumbs.jump, 25);
	if (!check(lobby, "a finger opens the lobby, with a stick and buttons on the screen")) return tab.close();
	await sleep(800); await tab.picture("phone-2-lobby");
	await tab.finger("touchStart", 260, 520); await sleep(60); await tab.finger("touchMove", 380, 520); await sleep(900);
	await tab.picture("phone-3-stick"); await tab.finger("touchEnd");
	const walked = await tab.state();
	check(walked.aliens[0][0] - lobby.aliens[0][0] > 1.5, `the thumb walks (${lobby.aliens[0]} to ${walked.aliens[0]})`);
	await sleep(500);
	const still = (await tab.state()).aliens[0]; await sleep(400);
	check(Math.abs((await tab.state()).aliens[0][0] - still[0]) < 0.1, "and stops when it lets go");
	await tab.tap(...lobby.thumbs.pause);
	check(await tab.see("Keep playing", 5), "the button at the top opens the menu");
	await sleep(400); await tab.picture("phone-4-menu");
	await tab.tapOn("Everybody to the minigames");
	await tab.until((s) => s.aliens[0][0] > 30, 5);
	await sleep(600); await tab.picture("phone-5-minigames");
	// The rest by the shortest way: the list of games.
	await tab.tap(...(await tab.state()).thumbs.pause); await tab.tapOn("Choose games"); await sleep(900);
	await tab.picture("phone-6-choose");
	await tab.tapOn("Play only this one");
	check(await tab.until((s) => s.phase === GUIDE, 25), "a finger chooses a game");
	await sleep(1200); await tab.picture("phone-7-how-to-play");
	await tab.tapOn("I am ready");
	check(await tab.until((s) => s.phase === PLAYING && s.thumbs.jump, 25), "and is ready: the game starts, with its own buttons");
	await sleep(1500); await tab.picture("phone-8-game");
	const then = await tab.state(); await sleep(4000); const now = await tab.state();
	const rate = (now.frames - then.frames) / (now.seconds - then.seconds);
	check(rate >= 40, `it runs at ${rate.toFixed(0)} frames a second (this PC, not a real phone)`);
	tab.fine("phone");
	await tab.close();
}

/** Full screen at the first click, the choice is remembered, and the pointer is away for whoever plays with keys or a controller. */
async function screen() {
	const full = "!!document.fullscreenElement", pointer = "getComputedStyle(document.getElementById('canvas')).cursor";
	const soon = async (tab, code, wanted) => { for (let i = 0; i < 40; i++) { if ((await tab.run(code)) === wanted) return true; await sleep(100); } return false; };
	const move = async (tab) => { for (let i = 0; i < 6; i++) { await tab.do("Input.dispatchMouseEvent", { type: "mouseMoved", x: 500 + i * 12, y: 300, button: "none" }); await sleep(30); } };
	const tab = await Tab.open(`${SITE}/play/?args=--report`);
	check(await soon(tab, "!!document.getElementById('full') && !document.getElementById('full').hidden", true), "while loading it says that a click fills the screen");
	await tab.see("Single Player", 40);
	check(!(await tab.run(full)), "not full before the first click (a browser forbids that)");
	await tab.click("Options");
	check(await soon(tab, full, true), "the first click fills the screen");
	check(await tab.see("Screen: Full", 5), "and the click still did its work: the options are open and say so");
	await tab.press("s");
	check(await soon(tab, pointer, "none"), "the pointer goes when somebody uses keys");
	await move(tab);
	check(await soon(tab, `${pointer} !== "none"`, true), "and comes back with the mouse");
	await tab.click("Screen: Full");
	check(await soon(tab, full, false), "the setting switches it off");
	await tab.do("Page.reload"); await sleep(1000);
	await tab.see("Single Player", 40);
	await tab.click("Options"); await sleep(1500);
	check(!(await tab.run(full)), "and that is remembered at the next visit");
	await tab.click("Screen: Window");
	check(await soon(tab, full, true), "the setting switches it on again");
	await tab.click("Back"); await tab.click("Single Player");
	check(await tab.until((s) => s.scene === "lobby" && Object.keys(s.aliens).length > 1, 20), "Single Player leads straight into the lobby, with CPUs");
	check(!(await tab.state()).texts.some(([t]) => /^(Sound|Shake|Rumble|Screen):/.test(t || "")), "no settings on the screen while you play");
	await tab.press("Tab"); await sleep(400); await tab.press("e"); await sleep(300);
	check(await tab.see("Sound: ", 5), "they are on a tab of their own in the menu");
	await tab.picture("options"); await tab.press("Escape"); await sleep(300);
	await menu(tab, "Everybody to the board games"); await tab.until((s) => s.aliens[0][0] < -30, 5);
	await tab.walk(-66.6, -1.7, 0.5);
	check(await tab.until((s) => s.scene === "big_little_house" && s.phase === GUIDE, 25), "the small stand in the room of the boards starts the experimental one");
	await tab.press(" ");
	await tab.until((s) => s.phase === PLAYING, 20);
	await move(tab);
	check(await soon(tab, `${pointer} !== "none"`, true), "in a game the pointer comes back when the mouse moves");
	check(await soon(tab, pointer, "none"), "and goes again when the mouse lies still");
	await tab.picture("screen-game");
	await tab.press("Tab"); await tab.click("Leave to main menu");
	check(await tab.until((s) => s.scene === "menu", 20) && await tab.see("Single Player", 5), "leaving a game leads back to the menu");
	tab.fine("full screen");
	await tab.close();
}

/** The page builds what the graphics card needs before the game asks (game/web/boot.js). Something new in the look? Then its list is old. */
async function ready(tab, who) {
	const shop = await tab.run("({ ...partyShop.count, names: partyShop.missed })");
	check(shop.known > 0 && shop.missed <= 3, `${who}: the page had the graphics ready (${shop.used} ready, ${shop.late} just in time, ${shop.missed} unknown)${shop.missed > 3 ? `. Run: sh tools/web.sh shaders. ${[...new Set(shop.names)].slice(0, 5).join(" | ")}` : ""}`);
}

/** From the floor in front of a door through the door: stops as soon as we are in the room behind it. */
async function through(tab, x, z) {
	await tab.walk(x, z, 0.4);
	await tab.key("w", true);
	await tab.until((s) => Math.abs(s.aliens[s.seat][0]) > 30, 3);
	await tab.key("w", false);
}

/** Tab opens the pause menu, then one of its buttons. */
async function menu(tab, button) {
	await tab.press("Tab"); await sleep(400); await tab.click(button); await sleep(400);
}

/** Two people and the host's CPUs in one room, all the way onto the board. */
async function cpus() {
	const host = await Tab.open(`${SITE}/play/?args=--report,--name=Mia`);
	await host.see("Single Player", 40);
	await host.click("Multiplayer");
	const lobby = await host.until((s) => s.scene === "lobby" && s.code, 20);
	if (!check(lobby, "a room opens")) return host.close();
	await through(host, 13.4, -1.0);
	check((await host.state()).aliens[0][0] > 90, "through the door of the settings");
	await host.picture("cpus-0-settings");
	await host.walk(113.7, -1.2, 0.6);
	await sleep(1500);
	check((await host.state()).players === 1, "standing in the ring alone adds nobody");
	await host.press(" "); await sleep(900); await host.press(" ");
	check(await host.until((s) => s.players === 3, 8), "in the ring of ADD CPU every press of jump adds one");
	await host.walk(114, 3.4);
	const { players } = await host.state();
	const friend = await Tab.open(`${SITE}/play/?room=${lobby.code}&args=--report,--name=Zoe`);
	const all = (s) => s.players === players + 1 && Object.keys(s.aliens).length === players + 1;
	check(await friend.until((s) => s.scene === "lobby" && all(s), 40) && await host.until(all, 5), `a friend sees the same ${players + 1} aliens`);
	await through(friend, 8.2, -2.6);
	await friend.walk(-120, -0.7, 0.6); await sleep(300); await friend.press(" ");
	check(await friend.see("Glasses", 5), "in the ring of the mirror, jump opens the wardrobe");
	await sleep(800); await friend.picture("cpus-0b-wardrobe");
	await friend.click("Hat"); await sleep(400); await friend.picture("cpus-0c-hats"); await friend.click("Party hat");
	const seat = (await friend.state()).seat;
	const dressed = (s) => s.aliens[seat]?.[2] > 0;
	check(await friend.until(dressed, 8) && await host.until(dressed, 5), "the friend puts on a hat, and the host sees it");
	const hats = Object.entries((await host.state()).aliens).filter(([at]) => at > 0 && at != seat).map(([, a]) => a[2]);
	check(hats.length === players - 1 && !hats.includes(0) && new Set(hats).size === hats.length, `every CPU wears a hat of its own (${hats})`);
	await friend.click("Done");
	await host.picture("cpus-1-lobby");
	await host.press("Tab"); await sleep(500); await host.picture("cpus-2-menu"); await host.press("Escape"); // Tab opens it, Esc closes it
	await sleep(300); await menu(host, "Everybody to the board games");
	await Promise.all([host.walk(-60.8, -1.7), friend.walk(-59.2, -1.7)]);
	const both = (test, seconds) => Promise.all([host, friend].map((t) => t.until(test, seconds)));
	check((await both((s) => s.scene === "great_bedroom" && s.phase === GUIDE, 25)).every(Boolean), "two people in the ring are enough: the board starts");
	await sleep(1000); await host.press(" "); await friend.press(" ");
	check((await both((s) => s.phase === PLAYING && Object.keys(s.aliens).length === players + 1, 25)).every(Boolean), "two people ready are enough: everybody plays");
	await sleep(4000);
	await friend.picture("cpus-3-board");
	await ready(host, "host with CPUs");
	host.fine("host with CPUs"); friend.fine("friend with CPUs");
	await friend.close(); await host.close();
}

/** A board game of two rounds with eight aliens, the minigames in between skipped. */
async function board() {
	const tab = await Tab.open(`${SITE}/play/?args=--board,--bots=7,--demo,--report,--rounds=2`);
	for (let round = 1; round <= 2; round++) {
		const there = await tab.until((s) => s.scene === "big_little_house" && s.phase === PLAYING, 40);
		if (!check(there, `round ${round}: the board is there`)) return tab.close();
		await sleep(14000);
		const then = await tab.state(), rate = (then.frames - there.frames) / (then.seconds - there.seconds);
		check(rate >= 45, `the board runs at ${rate.toFixed(0)} frames a second with eight aliens`);
		await tab.picture(`board-${round}`);
		const game = await tab.until((s) => s.scene !== "big_little_house" && s.phase === PLAYING, 40);
		if (!check(game, `round ${round}: then a minigame (${game?.scene})`)) return tab.close();
		await tab.press("Tab"); await tab.click("Skip this minigame");
	}
	check(await tab.until((s) => s.scene === "big_little_house" && s.phase === PLAYING, 40), "and back for the closing sale");
	await sleep(12000);
	await tab.picture("board-launch");
	check(await tab.until((s) => s.phase === 2, 20), "somebody flies home");
	await ready(tab, "board");
	tab.fine("board");
	await tab.close();
}

/** The big board, turn by turn: one round with eight aliens, then the awards and the launch. */
async function big() {
	const tab = await Tab.open(`${SITE}/play/?args=--board,--big,--bots=7,--demo,--report,--rounds=1,--no-minigames`);
	const there = await tab.until((s) => s.scene === "great_bedroom" && s.phase === PLAYING, 40);
	if (!check(there, "the big board is there")) return tab.close();
	for (const [name, wait] of [["round", 4000], ["roll", 4500], ["later", 14000]]) { await sleep(wait); await tab.picture(`big-${name}`); }
	const then = await tab.state(), rate = (then.frames - there.frames) / (then.seconds - there.seconds);
	check(rate >= 45, `the big board runs at ${rate.toFixed(0)} frames a second with eight aliens`);
	check(await tab.until((s) => s.phase === 2, 150), "eight turns, the awards, and somebody flies home");
	await tab.picture("big-end");
	await ready(tab, "big board");
	tab.fine("big board");
	await tab.close();
}

// All games with eight aliens, the heaviest the game gets. One at a time: side by side they slow each other down.
// lazy: nothing is built beforehand, so every shader takes the way of the unexpected one. The pictures must look the same.
async function games(lazy = false) {
	const tab = await Tab.open(`${SITE}/play/?args=--local,--bots=7,--demo,--mix,--report,--hurry`, false, { before: lazy ? "window.partyLazy = true" : "" });
	for (const old of readdirSync(PICTURES)) if (old.startsWith("game-")) rmSync(`${PICTURES}/${old}`);
	const seen = [], slow = [];
	let before = await tab.until((s) => s.phase >= 0, 40);
	while (before && !seen.includes(before.scene)) {
		const now = await tab.until((s) => s.phase === PLAYING, 20);
		if (!now) { check(false, `${before.scene} starts`); break; }
		seen.push(now.scene);
		await sleep(lazy ? 5000 : 2000);
		const then = await tab.state();
		const rate = (then.frames - now.frames) / (then.seconds - now.seconds);
		if (rate < 45) slow.push(`${now.scene} ${rate.toFixed(0)}`);
		await tab.picture(`game-${String(seen.length).padStart(2, "0")}-${now.scene}`);
		if (seen.length === GAMES) break;
		await tab.press("Tab");
		await tab.click("Skip this minigame");
		before = await tab.until((s) => s.phase >= 0 && s.scene !== now.scene, 20);
	}
	// In any order: Shuffle All shuffles.
	check([...seen].sort().join() === [...NAMES].sort().join(), `all ${GAMES} games start and run (${seen.length})`);
	if (lazy) { // one or two that only chance shows are no reason to stop; more means the list is old
		const [late, missed] = await tab.run("[partyShop.count.late, partyShop.missed]");
		check(late > 60 && missed.length <= 3, `every shader was built at the last moment (${late}, not on the list: ${missed.join(" | ") || "none"})`);
	}
	if (lazy) { tab.fine("all games, nothing beforehand"); return tab.close(); }
	check(slow.length === 0, `every game runs at 45 frames a second or more with eight aliens${slow.length ? `; too slow: ${slow.join(", ")}` : ""}`);
	await ready(tab, "all games");
	tab.fine("all games");
	await tab.close();
}

try {
	const parts = { page, found, online, cpus, phone, screen, board, big, games, live, lazy: () => games(true) };
	const wanted = ONLY ? [ONLY] : HERE ? ["page", "found", "online", "cpus", "phone", "screen", "board", "big", "games"] : ["page", "found", "live"];
	for (const part of wanted) await parts[part]();
} catch (error) { check(false, `the test itself: ${error.message}`); }
const { failures, passed } = score();
console.log(failures ? `BROWSER: ${failures} FAILED` : `BROWSER: ALL PASSED (${passed} checks). Look at web/pictures/ too.`);
finish(failures ? 1 : 0);
