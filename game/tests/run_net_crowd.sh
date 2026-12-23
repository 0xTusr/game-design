#!/bin/sh
# Eight copies of the game on this PC (no windows): a host and seven friends, then a ninth. About a minute.
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
LOGS="$(mktemp -d)"
"$GODOT" --headless --path "$PROJECT" res://tests/net_crowd.tscn -- --role=host > "$LOGS/0.log" 2>&1 &
sleep 2
for copy in 1 2 3 4 5 6 7; do
	"$GODOT" --headless --path "$PROJECT" res://tests/net_crowd.tscn -- --role=friend$copy > "$LOGS/$copy.log" 2>&1 &
done
sleep 5
"$GODOT" --headless --path "$PROJECT" res://tests/net_crowd.tscn -- --role=ninth > "$LOGS/9.log" 2>&1 &
wait
cat "$LOGS"/*.log | grep -E "PASS|FAIL|RESULT|most data|SCRIPT ERROR"
[ "$(cat "$LOGS"/*.log | grep -c 'RESULT: ALL PASSED')" -eq 9 ] && CODE=0 || CODE=1
rm -r "${LOGS:?}"
exit $CODE
