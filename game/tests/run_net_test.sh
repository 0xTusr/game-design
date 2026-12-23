#!/bin/sh
# Starts a host and a client process on this machine and checks they play together.
# Usage: sh game/tests/run_net_test.sh [address]   (address: this PC's own, 127.0.0.1 when left out)
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
"$GODOT" --headless --path "$PROJECT" res://tests/net_test.tscn -- --role=host > host.log 2>&1 &
HOST=$!
sleep 3
"$GODOT" --headless --path "$PROJECT" res://tests/net_test.tscn -- --role=client --address="${1:-127.0.0.1}" > client.log 2>&1
CLIENT_CODE=$?
wait $HOST
HOST_CODE=$?
grep -E "PASS|FAIL|RESULT|ERROR" host.log client.log
rm -f host.log client.log
[ $HOST_CODE -eq 0 ] && [ $CLIENT_CODE -eq 0 ]
