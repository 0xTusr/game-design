#!/bin/sh
# Starts a host and a client process on this machine and checks they play together.
# Usage: sh game/tests/run_net_test.sh [address]   (address: this PC's own, 127.0.0.1 when left out)
# Through the room server: ROOMS=ws://127.0.0.1:8787 in front (start it with: sh tools/web.sh serve)
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
LOGS="$(mktemp -d)"
[ -n "$ROOMS" ] && VIA="--room-server=$ROOMS --rooms=$(cygpath -m "$LOGS" 2>/dev/null || echo "$LOGS")" || VIA=""
"$GODOT" --headless --path "$PROJECT" res://tests/net_test.tscn -- --role=host $VIA > host.log 2>&1 &
HOST=$!
sleep 3
"$GODOT" --headless --path "$PROJECT" res://tests/net_test.tscn -- --role=client $VIA --address="${1:-127.0.0.1}" > client.log 2>&1
CLIENT_CODE=$?
wait $HOST
HOST_CODE=$?
grep -E "PASS|FAIL|RESULT|SCRIPT ERROR|  at: .*gd:" host.log client.log
BAD=0
grep -q "SCRIPT ERROR" host.log client.log && { echo "FAIL: script errors, a crash in the game we hand out"; BAD=1; }
rm -rf "${LOGS:?}"
rm -f host.log client.log
[ $BAD -eq 0 ] && [ $HOST_CODE -eq 0 ] && [ $CLIENT_CODE -eq 0 ]
