#!/bin/sh
# Runs on a Mac (GitHub's, or your own): unpacks the Mac zip, checks the signature, lets the game play by itself
# without a window, then opens the window and takes pictures. Usage: sh tools/build/try_mac.sh <the zip>
ZIP="$1"; OUT="$PWD/mac-try"; APP="$OUT/app/Party Invaders.app"; GAME="$APP/Contents/MacOS/Party Invaders"
mkdir -p "$OUT/app"
ditto -x -k "$ZIP" "$OUT/app" || exit 1   # the way the Finder unpacks it
codesign --verify --deep --strict --verbose=2 "$APP" || { echo "FAIL: the signature is not right"; exit 1; }
[ -x "$GAME" ] || { echo "FAIL: not marked as a program"; exit 1; }
sw_vers; sysctl -n machdep.cpu.brand_string; system_profiler SPDisplaysDataType | grep -iE "chipset|metal|resolution"

# finish <name> <pid>: still alive, no script errors, and the log proves that it really got into the game.
finish() {
	if kill -0 "$2" 2>/dev/null; then ALIVE=yes; kill "$2"; else ALIVE=no; fi
	wait "$2" 2>/dev/null
	[ $ALIVE = yes ] || { tail -30 "$OUT/$1.log"; echo "FAIL: $1: the game closed by itself"; return 1; }
	grep -hE "SCRIPT ERROR|Parse Error" "$OUT/$1.log" && { echo "FAIL: $1: script errors"; return 1; }
	grep -oE "res://scenes/[a-z_/]+\.(tscn|scn)" "$OUT/$1.log" | sort -u | tr '\n' ' '
	grep -qE "$3" "$OUT/$1.log" || { tail -30 "$OUT/$1.log"; echo "FAIL: $1: never got into the game"; return 1; }
	echo "PASS: $1"
}
# play <seconds> <name> <arguments>
play() {
	S="$1"; NAME="$2"; PROOF="$3"; shift 3
	"$GAME" --verbose --log-file "$OUT/$NAME.log" "$@" > /dev/null 2> "$OUT/$NAME-errors.log" &
	PID=$!
	sleep "$S"
	finish "$NAME" $PID "$PROOF"
}
play 60 games "scenes/minigames/" --headless -- --mix --bots=3 --demo & A=$!
play 60 board "scenes/board/" --headless -- --board --bots=3 --demo & B=$!
wait $A || BAD=1
wait $B || BAD=1

# window <name> <arguments>: GitHub's Macs draw slowly, so it gets three minutes and a picture now and then.
window() {
	NAME="$1"; shift
	"$GAME" --verbose --log-file "$OUT/$NAME.log" "$@" > /dev/null 2> "$OUT/$NAME-errors.log" &
	PID=$!
	for T in 20 40 60 90 120 180; do
		sleep $((T - ${LAST:-0})); LAST=$T
		screencapture -x "$OUT/$NAME-$T.png"
		echo "$NAME after $T s: $(ps -o %cpu=,rss= -p $PID)"
	done
	LAST=0
	sample $PID 3 -file "$OUT/$NAME-busy.txt" > /dev/null 2>&1
	finish "$NAME" $PID "scenes/"
}
# GitHub's Intel Macs are virtual and have no usable graphics card: the engine stops before our game begins. Says nothing about a real one.
DRAWN=yes
window menu || DRAWN=no
[ $DRAWN = no ] || window table -- --board --bots=3 --demo || DRAWN=no
if [ $DRAWN = no ]; then
	if [ "$(uname -m)" = x86_64 ]; then echo "LOOK: no picture on this Intel Mac, not counted"; else BAD=1; fi
fi
[ -z "$BAD" ] && echo "MAC: ALL PASSED"
[ -z "$BAD" ]
