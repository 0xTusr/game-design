// Tells Bing and the other search engines of indexnow.org which pages are new: node web/indexnow.mjs https://our.address
// The "key" is the file <key>.txt on our own website. It is public on purpose: it only proves that the website is ours. Google does not take part.
import { readFileSync, readdirSync } from "node:fs";

const site = process.argv[2].replace(/\/$/, "");
const key = readdirSync(new URL("site/", import.meta.url)).find((file) => /^[0-9a-f]{32}\.txt$/.test(file)).slice(0, -4);
const map = await (await fetch(`${site}/sitemap.xml`)).text();
const urlList = [...map.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]);
const answer = await fetch("https://api.indexnow.org/indexnow", {
	method: "POST", headers: { "Content-Type": "application/json; charset=utf-8" },
	body: JSON.stringify({ host: new URL(site).host, key, keyLocation: `${site}/${key}.txt`, urlList }),
});
console.log(`Search engines told about ${urlList.length} pages: ${readFileSync(new URL(`site/${key}.txt`, import.meta.url), "utf8") === key ? "" : "WRONG KEY FILE, "}${answer.status} ${answer.statusText}`);
