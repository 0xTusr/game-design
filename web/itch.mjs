// Makes the browser game for itch.io out of the website's own: node web/itch.mjs <folder to make> <address of our website>
// There it runs in a frame on somebody else's address. So everything it needs lies in one folder, and rooms and invites go to our website:
// a friend with the link plays on our site, in the same room.
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const [OUT, HOME] = process.argv.slice(2);
if (!OUT || !/^https?:\/\/[^/]+$/.test(HOME || "")) { console.log("node web/itch.mjs <folder to make> https://our.website"); process.exit(1); }
const DIST = new URL("dist/", import.meta.url);
if (existsSync(OUT) && !existsSync(join(OUT, "packed"))) { console.log(`${OUT} is something else, not a game for itch.io`); process.exit(1); }
rmSync(OUT, { recursive: true, force: true });
mkdirSync(OUT, { recursive: true });
cpSync(new URL("play/", DIST), OUT, { recursive: true });
for (const [from, to] of [["icon.png", "icon.png"], ["fonts/fredoka.woff2", "fredoka.woff2"], ["fonts/OFL.txt", "OFL.txt"], ["img/logo-small.webp", "logo-small.webp"]]) cpSync(new URL(from, DIST), join(OUT, to));

let page = readFileSync(join(OUT, "index.html"), "utf8");
const swap = (from, to) => { if (!page.includes(from)) throw new Error(`index.html has no ${from}`); page = page.replaceAll(from, () => to); };
// itch.io sends a file that ends in .br as brotli, with the kind of what stands before it.
for (const file of readdirSync(join(OUT, "packed"))) {
	if (!page.includes(`packed/${file}`)) { rmSync(join(OUT, "packed", file)); continue; } // of an older version
	renameSync(join(OUT, "packed", file), join(OUT, "packed", `${file}.br`));
	swap(`packed/${file}`, `packed/${file}.br`);
}
for (const file of readdirSync(join(OUT, "files"))) if (!page.includes(`files/${file}`)) rmSync(join(OUT, "files", file));
swap("../fonts/fredoka.woff2", "fredoka.woff2");
swap("../img/logo-small.webp", "logo-small.webp");
swap("../icon.png", "icon.png");
swap('<p><a href="../">Back to the start page</a></p>', "");
// A frame may not always copy the modern way.
swap("</title>", `</title>
<script>
window.partyHome = ${JSON.stringify(HOME)};
const copy = navigator.clipboard?.writeText.bind(navigator.clipboard);
if (copy) navigator.clipboard.writeText = (text) => copy(text).catch(() => {
	const box = Object.assign(document.createElement("textarea"), { value: text, style: "position:fixed;opacity:0" });
	document.body.append(box); box.select(); document.execCommand("copy"); box.remove(); document.getElementById("canvas").focus();
});
</script>`);
writeFileSync(join(OUT, "index.html"), page);
if (page.includes('"../') || page.includes("(../")) throw new Error("something still points outside the folder");
const files = readdirSync(OUT, { recursive: true, withFileTypes: true }).filter((f) => f.isFile());
console.log(`${OUT} is ready for itch.io: ${files.length} files, rooms at ${HOME}`);
