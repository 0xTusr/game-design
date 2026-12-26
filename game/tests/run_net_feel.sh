#!/bin/sh
# How long does a friend wait for their own alien, on a connection of 90 ms there and back that is not very steady? About a minute.
#   sh run_net_feel.sh               now
#   ONLY=2 sh run_net_feel.sh        only the second row of games (20 s)
#   sh run_net_feel.sh --as-before   without walking ahead (OwnSteps), to compare
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
LOGS="$(mktemp -d)"
pair() { # number, games
	python "$PROJECT/tests/udp_storm.py" 2525$1 2515$1 45 15 1 85 > /dev/null 2>&1 & STORM=$!
	timeout 85 "$GODOT" --headless --path "$PROJECT" res://tests/net_feel.tscn -- --role=host --port=2515$1 --games=$2 $MORE > "$LOGS/$1-host.log" 2>&1 & HOST=$!
	timeout 85 "$GODOT" --headless --path "$PROJECT" res://tests/net_feel.tscn -- --role=friend --port=2515$1 --join-port=2525$1 --games=$2 $MORE > "$LOGS/$1-friend.log" 2>&1
	wait $HOST; kill $STORM 2>/dev/null
}
MORE="$*"
[ "${ONLY:-1}" = 1 ] && pair 1 slick_rink,battery_thieves,trace_race,sock_bop,lava_carpet,high_tide &
[ "${ONLY:-2}" = 2 ] && pair 2 shelf_scramble,laser_hop,bedroom_dash,biscuit_tower,snack_stack &
[ "${ONLY:-3}" = 3 ] && pair 3 card_flip,hot_core,toy_traffic,brick_breach,tumble_room,rollaway &
[ "${ONLY:-4}" = 4 ] && pair 4 lights_out,bath_crossing,memory_maze,clone_audit,slipper_derby,blaster_coaster &
wait
cat "$LOGS"/*-friend.log | grep -E "FEEL|FAIL|report|^P[0-9]|SCRIPT|gd:|^ +[0-9]"
GOOD=$(cat "$LOGS"/*.log | grep -c "RESULT: ALL PASSED")
grep -q "SCRIPT ERROR" "$LOGS"/*.log && { grep -A3 "SCRIPT ERROR" "$LOGS"/*.log | head -20; GOOD=0; }
COPIES=$([ -n "$ONLY" ] && echo 2 || echo 8)
echo "$GOOD of $COPIES copies finished well"
rm -rf "${LOGS:?}"
[ $GOOD -eq $COPIES ]
