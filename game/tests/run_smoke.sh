#!/bin/sh
# Runs the six parts of the smoke test the test of the big board (7), of the thumbs on a phone (8) and of the sound (9), four at a time. Each must print ALL PASSED.
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
LOGS="$(mktemp -d)"
export GODOT PROJECT LOGS
# A typing mistake in a test would let every part wait for its time limit: look for one first (3 s).
for SCENE in smoke_test trek_test touch_test sound_test; do
  "$GODOT" --headless --path "$PROJECT" --quit-after 2 res://tests/$SCENE.tscn -- --part=0 2>&1 | grep -A1 "Parse Error" && { echo "FAIL: $SCENE does not load"; rmdir "$LOGS"; exit 1; }
done
printf '%s\n' 6 5 4 1 2 3 7 8 9 | xargs -P "${AT_ONCE:-4}" -I % sh -c 'SCENE=smoke_test; [ % = 7 ] && SCENE=trek_test; [ % = 8 ] && SCENE=touch_test; [ % = 9 ] && SCENE=sound_test; timeout 150 "$GODOT" --headless --path "$PROJECT" --fixed-fps 60 res://tests/$SCENE.tscn -- --part=% > "$LOGS/%.log" 2>&1'
grep -hE "FAIL|SCRIPT ERROR|  at: .*gd:" "$LOGS"/*.log
grep -c "PASS:\|PASS " "$LOGS"/*.log | sed 's|.*/|part |'
grep -h "RESULT" "$LOGS"/*.log
[ "$(grep -h "RESULT: ALL PASSED" "$LOGS"/*.log | wc -l)" -eq 9 ]
CODE=$?
# An error the editor only prints is a crash in the game we hand out.
grep -q "SCRIPT ERROR" "$LOGS"/*.log && { echo "FAIL: script errors, see above"; CODE=1; }
rm -f "$LOGS"/*.log
rmdir "$LOGS"
exit $CODE
