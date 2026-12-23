// After a deploy: waits until the website hands out the new pages and every file, ten times in a row. For up to a minute some of
// Cloudflare's computers still have the old version.      node web/settled.mjs https://...
import { readFileSync, readdirSync, statSync } from "node:fs";

const SITE = process.argv[2].replace(/\/$/, ""), DIST = new URL("./dist/", import.meta.url);
const files = [];
(function walk(folder) {
	for (const name of readdirSync(new URL(folder, DIST))) statSync(new URL(folder + name, DIST)).isDirectory() ? walk(`${folder}${name}/`) : files.push(folder + name);
})("./");
const plain = files.map((f) => f.slice(1)).filter((f) => !/_headers$|\.html$/.test(f));
const page = async (path, file) => (await (await fetch(SITE + path, { cache: "no-store" })).text()) === readFileSync(new URL(file, DIST), "utf8");

async function good() {
	const pages = await Promise.all([page("/", "index.html"), page("/play/", "play/index.html")]);
	const there = await Promise.all(plain.map(async (f) => (await fetch(SITE + f, { method: "HEAD" })).status === 200));
	return [...pages, ...there].every(Boolean);
}

const began = Date.now();
for (let row = 0; row < 10;) {
	row = (await good().catch(() => false)) ? row + 1 : 0;
	if (Date.now() - began > 240e3) { console.log("FAILED: the new version is not everywhere after four minutes"); process.exit(1); }
	await new Promise((go) => setTimeout(go, 1500));
}
console.log(`The new version is everywhere, after ${Math.round((Date.now() - began) / 1000)} seconds.`);
