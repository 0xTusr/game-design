// Turns Godot's web export into files that a browser downloads once and keeps: node web/pack.mjs <folder play/>
// Every big file gets a name made from its content. The page (index.html) names them, so a new version is never mixed with an old one.
//   packed/  brotli, sent as it is by web/worker.js: the engine 40 -> 7 MB, the game
//   files/   as they are: the page's scripts and the films
import { createHash } from "node:crypto";
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brotliCompressSync, constants as z } from "node:zlib";

const PLAY = process.argv[2];
const ROOT = new URL("..", import.meta.url);
const CACHE = new URL("web/.wrangler/brotli/", ROOT); // the engine takes a minute and only changes with Godot
const name = (bytes) => createHash("sha256").update(bytes).digest("hex").slice(0, 12);
for (const folder of ["packed", "files"]) mkdirSync(join(PLAY, folder), { recursive: true });
mkdirSync(CACHE, { recursive: true });

function pack(bytes, kind) {
	const file = `${kind}-${name(bytes)}`, kept = new URL(`${file}.br`, CACHE);
	if (!existsSync(kept)) {
		for (const old of readdirSync(CACHE)) if (old.startsWith(`${kind}-`)) rmSync(new URL(old, CACHE));
		writeFileSync(kept, brotliCompressSync(bytes, { params: { [z.BROTLI_PARAM_QUALITY]: 11, [z.BROTLI_PARAM_LGWIN]: 24, [z.BROTLI_PARAM_SIZE_HINT]: bytes.length } }));
	}
	const out = `packed/${file}${kind === "engine" ? ".wasm" : ".bin"}`;
	cpSync(kept, join(PLAY, out));
	console.log(`${out}: ${(bytes.length / 1e6).toFixed(1)} -> ${(readFileSync(kept).length / 1e6).toFixed(1)} MB`);
	return { url: out, size: bytes.length };
}
function keep(bytes, kind, ending) {
	const out = `files/${kind}-${name(bytes)}.${ending}`;
	writeFileSync(join(PLAY, out), bytes);
	return out;
}

const engine = pack(readFileSync(join(PLAY, "index.wasm")), "engine");
const game = pack(readFileSync(join(PLAY, "index.pck")), "game");
const list = new URL("web/shaders.json.br", ROOT);
let shaders = null;
if (existsSync(list)) {
	const bytes = readFileSync(list);
	shaders = `packed/shaders-${name(bytes)}.json`;
	writeFileSync(join(PLAY, shaders), bytes);
}
const films = {};
const clips = new URL("game/assets/clips/", ROOT);
for (const file of readdirSync(clips).filter((f) => f.endsWith(".ogv"))) films[file.slice(0, -4)] = keep(readFileSync(new URL(file, clips)), file.slice(0, -4), "ogv");
const loader = keep(readFileSync(join(PLAY, "index.js")), "engine", "js");
const boot = keep(readFileSync(new URL("game/web/boot.js", ROOT)), "boot", "js");

let page = readFileSync(join(PLAY, "index.html"), "utf8");
const swap = (from, to) => { if (!page.includes(from)) throw new Error(`index.html has no ${from}`); page = page.replace(from, () => to); };
swap("/*FILES*/{}", JSON.stringify({ engine, game, shaders, films }));
swap('<script src="index.js">', `<script src="${loader}">`);
swap('<script src="boot.js">', `<script src="${boot}">`);
swap("</title>", `</title>\n${[engine.url, game.url, shaders].filter(Boolean).map((url) => `<link rel="preload" href="${url}" as="fetch" crossorigin>`).join("\n")}`);
writeFileSync(join(PLAY, "index.html"), page);
for (const file of ["index.wasm", "index.pck", "index.js", "index.png"]) rmSync(join(PLAY, file), { force: true });

// Link previews and search engines want whole addresses. Ours comes from web/domain.txt, which is not on GitHub.
const domain = new URL("web/domain.txt", ROOT);
const site = existsSync(domain) ? `https://${readFileSync(domain, "utf8").trim()}` : "";
const version = /^config\/version="([^"]*)"/m.exec(readFileSync(new URL("game/project.godot", ROOT), "utf8"))[1];
for (const file of ["index.html", "minigames/index.html", "play-with-friends/index.html", "games-like-mario-party/index.html", "robots.txt", "sitemap.xml", "play/index.html"]) {
	const path = join(PLAY, "..", file);
	writeFileSync(path, readFileSync(path, "utf8").replaceAll("%SITE%", site).replaceAll("%VERSION%", version).replaceAll("%TODAY%", new Date().toISOString().slice(0, 10)));
}
