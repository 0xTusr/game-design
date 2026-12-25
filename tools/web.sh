#!/bin/sh
# The website: download page, browser game and room server together.
#   sh tools/web.sh build     makes web/dist
#   sh tools/web.sh serve     runs it on this PC: http://localhost:8787
#   sh tools/web.sh shaders   after a change to a look or a map: writes down what the graphics card has to build (serve must run)
#   sh tools/web.sh deploy    builds, puts it online and tests the real website (once before: sh tools/web.sh login)
#   sh tools/web.sh live https://...   only tests the real website
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
WRANGLER="${WRANGLER:-D:/tools/wrangler/node_modules/wrangler/bin/wrangler.js}"
[ -f "$WRANGLER" ] && RUN="node $WRANGLER" || RUN="npx --yes wrangler@4"
export WRANGLER_SEND_METRICS=false
LIMIT=$((25 * 1024 * 1024))

build() {
	OUT="$ROOT/web/dist-next"
	rm -rf "${OUT:?}"
	mkdir -p "$OUT/play" "$ROOT/web/dist"
	cp -r "$ROOT/web/site/." "$OUT/"
	"$GODOT" --headless --path "$ROOT/game" --import > /dev/null 2>&1 || true
	"$GODOT" --headless --path "$ROOT/game" --export-release Web "$OUT/play/index.html" > "$ROOT/web/build.log" 2>&1 || { tail -20 "$ROOT/web/build.log"; exit 1; }
	for FILE in index.html index.js index.wasm index.pck; do
		[ -s "$OUT/play/$FILE" ] || { echo "FAILED: no $FILE, see web/build.log"; exit 1; }
	done
	node "$ROOT/web/pack.mjs" "$OUT/play"  # names that never change content, packed small
	# Swap in the finished files. Never empties dist: a running `serve` loses its way then.
	(cd "$ROOT/web/dist" && find . -type f) | while read -r FILE; do [ -e "$OUT/$FILE" ] || rm "$ROOT/web/dist/$FILE"; done
	cp -r "$OUT/." "$ROOT/web/dist/"
	rm -rf "${OUT:?}"
	check
}

check() {
	BIG="$(find "$ROOT/web/dist" -type f -size +"$LIMIT"c)"
	[ -z "$BIG" ] || { echo "FAILED: Cloudflare takes files up to 25 MB, too big: $BIG"; exit 1; }
	echo "web/dist is ready: $(find "$ROOT/web/dist" -type f | wc -l) files, $(du -sm "$ROOT/web/dist" | cut -f1) MB, none over 25 MB"
}

live() { # rooms, page and the start of the game, on the real thing
	[ -n "$1" ] || { echo "Which address? sh tools/web.sh live https://..."; exit 1; }
	for TRY in $(seq 1 60); do  # a new address needs a moment before it works
		[ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$1/")" = 200 ] && break
		[ "$TRY" = 1 ] && echo "Waiting until $1 answers..."
		sleep 3
	done
	node "$ROOT/web/test.mjs" "$(echo "$1" | sed 's/^http/ws/; s#/$##')"
	node "$ROOT/web/browser_test.mjs" "$1"
}

deploy() {
	VERSION="$(sed -n 's/^config\/version="\([^"]*\)".*/\1/p' "$ROOT/game/project.godot")"
	# The Windows button leads to the newest release on GitHub: both should be the same version.
	[ -n "$(git -C "$ROOT" ls-remote --tags origin "v$VERSION")" ] || { echo "v$VERSION is not on GitHub yet: sh tools/publish.sh first."; exit 1; }
	build
	cd "$ROOT/web"
	rm -f deploy.log
	# Your own address, like party.example.com, stands in web/domain.txt (not on GitHub). Without it: only workers.dev.
	NAME="$(tr -d ' \r\n' < domain.txt 2>/dev/null || true)"
	[ -z "$NAME" ] || { DOMAIN="--domain $NAME"; WEBSITE="https://$NAME"; }
	WRANGLER_OUTPUT_FILE_PATH="$ROOT/web/deploy.log" $RUN deploy $DOMAIN  # on screen, because the first time it may ask something
	URL="${WEBSITE:-$(grep -oE 'https://[a-zA-Z0-9.-]+\.workers\.dev' deploy.log | head -1)}"
	# For a few seconds some of Cloudflare's computers still hand out the old page, which asks for files that are gone.
	node settled.mjs "$URL"
	live "$URL"
	node "$ROOT/web/indexnow.mjs" "$URL" || true  # Bing and others; Google reads the sitemap by itself
	echo "Online: $URL (version $VERSION)"
}

case "$1" in
	build) build ;;
	serve) cd "$ROOT/web" && exec $RUN dev --port "${PORT:-8787}" --ip 127.0.0.1 ${ITCH:+--var "ALLOWED_ORIGINS:https://html-classic.itch.zone,http://127.0.0.1:8790"} ;;
	shaders) build; node "$ROOT/web/shaders.mjs" "http://localhost:${PORT:-8787}" "$2" && build ;;
	login) $RUN login ;;
	deploy) deploy ;;
	live) live "$2" ;;
	*) sed -n '2,7p' "$0"; exit 1 ;;
esac
