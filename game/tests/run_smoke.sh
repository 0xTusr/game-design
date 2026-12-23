#!/bin/sh
# Runs the six parts of the smoke test, four at a time. Every part must print ALL PASSED.
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
LOGS="$(mktemp -d)"
export GODOT PROJECT LOGS
printf '%s\n' 6 5 4 1 2 3 | xargs -P 4 -I % sh -c 'timeout 150 "$GODOT" --headless --path "$PROJECT" --fixed-fps 60 res://tests/smoke_test.tscn -- --part=% > "$LOGS/%.log" 2>&1'
grep -hE "FAIL|SCRIPT ERROR|  at: .*gd:" "$LOGS"/*.log
grep -c "PASS:\|PASS " "$LOGS"/*.log | sed 's|.*/|part |'
grep -h "RESULT" "$LOGS"/*.log
[ "$(grep -h "RESULT: ALL PASSED" "$LOGS"/*.log | wc -l)" -eq 6 ]
CODE=$?
# An error the editor only prints is a crash in the game we hand out.
grep -q "SCRIPT ERROR" "$LOGS"/*.log && { echo "FAIL: script errors, see above"; CODE=1; }
rm -f "$LOGS"/*.log
rmdir "$LOGS"
exit $CODE
