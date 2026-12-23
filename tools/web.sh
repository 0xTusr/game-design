#!/bin/sh
# The website: download page, browser game and room server together.
#   sh tools/web.sh build     makes web/dist
#   sh tools/web.sh serve     runs it on this PC: http://localhost:8787
#   sh tools/web.sh deploy    builds, checks and puts it online (once before: sh tools/web.sh login)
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
	gzip -9 -n -c "$OUT/play/index.wasm" > "$OUT/play/engine.bin"  # unpacked again in game/web/shell.html
	rm "$OUT/play/index.wasm" "$OUT/play/index.png" 2>/dev/null || true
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

case "$1" in
	build) build ;;
	serve) cd "$ROOT/web" && exec $RUN dev --port "${PORT:-8787}" --ip 127.0.0.1 ;;
	login) $RUN login ;;
	deploy) build; cd "$ROOT/web" && $RUN deploy ;;
	*) sed -n '2,5p' "$0"; exit 1 ;;
esac
