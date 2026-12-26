#!/bin/sh
# The real way through an online evening, IN A RELEASE BUILD: lobby, game, lobby, next game, for all games,
# and a whole board match with its minigames. In most of them two computer players join in (run_net_test.sh plays
# every game without them).
# A mistake that only prints an error in the editor crashes the game people play, so this one has to run in
# the same kind of build. Seven pairs of host and friend at a time, no windows, about a minute.
# Through the room server: ROOMS=ws://127.0.0.1:8787 in front (start it with: sh tools/web.sh serve)
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
OUT="${FLOW_OUT:-D:/ProjectParty/builds/flowtest}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
LOGS="$(mktemp -d)"
[ -n "$ROOMS" ] && VIA="--room-server=$ROOMS --rooms=$(cygpath -m "$LOGS" 2>/dev/null || echo "$LOGS")" || VIA=""
mkdir -p "$OUT"
rm -f "$OUT/ready.txt"
"$GODOT" --headless --path "$PROJECT" --import > /dev/null 2>&1
"$GODOT" --headless --path "$PROJECT" --export-release FlowTest "$OUT/FlowTest.exe" > "$LOGS/build.txt" 2>&1
date > "$OUT/ready.txt"  # run_net_chaos.sh release waits for this, so both can start together
pair() { # number, how, games, computer players
	timeout 100 "$OUT/FlowTest.exe" --headless -- $VIA --role=host --port=2510$1 --by=$2 --games=$3 --cpus=$4 > "$LOGS/$1-host.log" 2>&1 &
	A=$!
	timeout 100 "$OUT/FlowTest.exe" --headless -- $VIA --role=friend --port=2510$1 --by=$2 --games=$3 --cpus=$4 > "$LOGS/$1-friend.log" 2>&1
	[ $? -eq 0 ] || echo "pair $1: FAIL, the friend stopped with an error or crashed" >> "$LOGS/end.txt"
	wait $A || echo "pair $1: FAIL, the host stopped with an error or crashed" >> "$LOGS/end.txt"
}
pair 1 pad slick_rink,battery_thieves,trace_race,sock_bop,lava_carpet,shelf_scramble,high_tide 2 &
pair 2 picker slipper_derby,laser_hop,bedroom_dash,biscuit_tower,snack_stack,card_flip 2 &
pair 3 pad hot_core,toy_traffic,brick_breach,tumble_room,clone_audit,rollaway,blaster_coaster 2 &
pair 4 picker one_putt,big_catch,lights_out,bath_crossing,memory_maze,paper_pilots 2 &
pair 5 board "" 0 &
pair 6 board "" 2 &
pair 7 trek "" 0 &
wait
grep -hE "FAIL" "$LOGS"/*.log "$LOGS/end.txt" 2>/dev/null
GOOD=$(cat "$LOGS"/*.log | grep -c "RESULT: ALL PASSED")
echo "$(cat "$LOGS"/*.log | grep -c "PASS ") checks passed, $GOOD of 14 copies finished without a crash"
CODE=0
{ [ "$GOOD" -eq 14 ] && [ ! -f "$LOGS/end.txt" ]; } || { CODE=1; echo "Logs: $LOGS"; }
[ $CODE -eq 0 ] && rm -rf "${LOGS:?}"
exit $CODE
