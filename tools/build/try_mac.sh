#!/bin/sh
# Runs on a Mac (GitHub's, or your own): unpacks the Mac zip, checks the signature, lets the game play by itself
# without a window, then opens the window and takes pictures. Usage: sh tools/build/try_mac.sh <the zip>
ZIP="$1"; OUT="$PWD/mac-try"; APP="$OUT/app/Party Invaders.app"; GAME="$APP/Contents/MacOS/Party Invaders"
mkdir -p "$OUT/app"
ditto -x -k "$ZIP" "$OUT/app" || exit 1   # the way the Finder unpacks it
codesign --verify --deep --strict --verbose=2 "$APP" || { echo "FAIL: the signature is not right"; exit 1; }
[ -x "$GAME" ] || { echo "FAIL: not marked as a program"; exit 1; }

# play <seconds> <name> <arguments>: it must stay alive that long and print no script error.
play() {
	SECONDS_TO_PLAY="$1"; NAME="$2"; shift 2
	"$GAME" "$@" > "$OUT/$NAME.log" 2>&1 &
	PID=$!
	sleep "$SECONDS_TO_PLAY"
	[ "$NAME" = window ] && screencapture -x "$OUT/$NAME.png"
	if kill -0 $PID 2>/dev/null; then ALIVE=yes; kill $PID; else ALIVE=no; fi
	wait $PID 2>/dev/null
	tail -5 "$OUT/$NAME.log"
	[ $ALIVE = yes ] || { echo "FAIL: $NAME: the game closed by itself"; return 1; }
	grep -E "SCRIPT ERROR|Parse Error" "$OUT/$NAME.log" && { echo "FAIL: $NAME: script errors"; return 1; }
	echo "PASS: $NAME"
}
play 60 games --headless -- --mix --bots=3 --demo || exit 1
play 60 board --headless -- --board --bots=3 --demo || exit 1
# GitHub's Macs have no normal graphics card: a window that fails there is worth a look, but stops nothing.
play 40 window -- --board --bots=3 --demo || echo "LOOK: the window did not work on this Mac"
echo "MAC: ALL PASSED"
