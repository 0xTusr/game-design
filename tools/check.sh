#!/bin/sh
# Everything that has to work before a release, for Windows and for the browser. About half an hour, no windows.
#   sh tools/check.sh            all of it
#   sh tools/check.sh game       only the game and friends PC to PC (Windows)
#   sh tools/check.sh web        only the browser version: rooms, website, a real Chrome
# At most two things at a time, so the PC stays cool. Ends with one line per test; what failed is printed in full.
cd "$(dirname "$0")/.." || exit 1
ROOT="$(pwd -W 2>/dev/null || pwd)"
WHAT="${1:-all}"
export GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
LOGS="$(mktemp -d)"
SITE="http://localhost:8787"
ROOMS_AT="ws://127.0.0.1:8787"
SERVER=""

run() { # name, command: runs in its own folder, because some tests write their logs where they stand
	mkdir -p "$LOGS/$1" && cd "$LOGS/$1" || return
	START=$(date +%s)
	if sh -c "$2" > "$LOGS/$1.log" 2>&1; then echo "ok      $1  ($(($(date +%s) - START)) s)"
	else echo "FAILED  $1  ($(($(date +%s) - START)) s)"; fi | tee "$LOGS/$1.end"
}
T="$ROOT/game/tests"

"$GODOT" --headless --path "$ROOT/game" --import > "$LOGS/import.txt" 2>&1
if [ "$WHAT" != web ]; then
	run smoke "sh '$T/run_smoke.sh'"
	run friends-crowd "sh '$T/run_net_crowd.sh'" & A=$!; run friends-test "sleep 2; sh '$T/run_net_test.sh'" & wait $A $!
	run friends-feel "sh '$T/run_net_feel.sh'"
	run friends-evening "sh '$T/run_net_flow.sh'"
	run friends-trouble "sh '$T/run_net_chaos.sh'"
	run friends-trouble-release "sh '$T/run_net_chaos.sh' release"
fi
if [ "$WHAT" != game ]; then
	run web-build "sh '$ROOT/tools/web.sh' build"
	if ! curl -s -o /dev/null "$SITE/"; then
		(cd "$ROOT/web" && exec sh "$ROOT/tools/web.sh" serve) > "$LOGS/server.txt" 2>&1 &
		SERVER=$!
		for TRY in $(seq 1 60); do curl -s -o /dev/null "$SITE/" && break; sleep 0.5; done
	fi
	WEB_OUT="D:/ProjectParty/builds/flowtest-web"
	run web-rooms "node '$ROOT/web/test.mjs' $ROOMS_AT"
	run web-app "node '$ROOT/web/app_test.mjs' $SITE"
	# Not a bare "wait": that also waits for the server above, for ever.
	run web-crowd "ROOMS=$ROOMS_AT sh '$T/run_net_crowd.sh'" & A=$!; run web-friends "ROOMS=$ROOMS_AT sh '$T/run_net_test.sh'" & wait $A $!
	run web-evening "FLOW_OUT=$WEB_OUT ROOMS=$ROOMS_AT sh '$T/run_net_flow.sh'"
	run web-trouble "ROOMS=$ROOMS_AT sh '$T/run_net_chaos.sh'"
	run web-trouble-release "FLOW_OUT=$WEB_OUT ROOMS=$ROOMS_AT sh '$T/run_net_chaos.sh' release"
	run web-late "node '$ROOT/web/browser_test.mjs' $SITE lazy"
	[ ! -f "${FIREFOX:-C:/Program Files/Mozilla Firefox/firefox.exe}" ] || run web-firefox "node '$ROOT/web/firefox.mjs' $SITE"
	run web-browser "node '$ROOT/web/browser_test.mjs' $SITE"
	[ -z "$SERVER" ] || kill "$SERVER" 2>/dev/null
fi
cd "$ROOT" || exit 1
echo
BAD=0
for END in "$LOGS"/*.end; do
	grep -q FAILED "$END" || continue
	BAD=1; NAME="$(basename "$END" .end)"
	echo "---- $NAME"; grep -E "FAIL|ERROR|rror:|  at: " "$LOGS/$NAME.log" | head -30; echo "     all of it: $LOGS/$NAME.log"
done
if [ $BAD = 0 ]; then echo "CHECK ($WHAT): ALL PASSED"; [ "$WHAT" = game ] || echo "Now look at web/pictures/ yourself: python tools/pictures.py puts them on two sheets."; fi
exit $BAD
