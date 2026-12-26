#!/bin/sh
# Online evenings where everything goes wrong (see net_chaos.gd), without windows, about two and a half minutes.
#   sh run_net_chaos.sh            with the editor's engine: finds mistakes that only print an error
#   sh run_net_chaos.sh release    the same in a release build: must not crash (after run_net_flow.sh, which builds it)
#   SEED=5 sh run_net_chaos.sh     other random buttons, and other moments of leaving
# Through the room server: ROOMS=ws://127.0.0.1:8787 in front (start it with: sh tools/web.sh serve)
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
RELEASE="${FLOW_OUT:-D:/ProjectParty/builds/flowtest}/FlowTest.exe"
SEED="${SEED:-1}"
LOGS="$(mktemp -d)"
[ -n "$ROOMS" ] && VIA="--room-server=$ROOMS --rooms=$(cygpath -m "$LOGS" 2>/dev/null || echo "$LOGS")" || VIA=""
[ "$1" = release ] && KIND=release || KIND=debug
if [ $KIND = release ]; then
	READY="$(dirname "$RELEASE")/ready.txt"
	for TRY in $(seq 1 60); do [ -f "$READY" ] && break; sleep 0.5; done
	[ -f "$READY" ] || { echo "No release build: start run_net_flow.sh first"; exit 1; }
fi
copy() { # log name, then the options
	NAME=$1; shift
	if [ $KIND = release ]; then timeout 100 "$RELEASE" --headless -- --chaos --seed=$SEED $VIA "$@" > "$LOGS/$NAME.log" 2>&1
	else timeout 100 "$GODOT" --headless --path "$PROJECT" res://tests/net_chaos.tscn -- --seed=$SEED $VIA "$@" > "$LOGS/$NAME.log" 2>&1; fi
	CODE=$?  # 124 = stood still until we stopped it, 1 = a check failed, anything else = it died
	[ $CODE -eq 0 ] || echo "[$NAME] ended with code $CODE at $(date +%T)" >> "$LOGS/$NAME.log"
}
party() { # number, games: a host, three friends (one leaves all the time, one sends rubbish) and two computer players
	for ROLE in host friend quitter nasty; do copy "party$1-$ROLE" --role=$ROLE --friends=3 --cpus=2 --port=2511$1 --games=$2 & done; wait
}
duel() { # number, games: a host and one friend who leaves, so the host is alone in the game
	for ROLE in host quitter; do copy "duel$1-$ROLE" --role=$ROLE --friends=1 --port=2512$1 --games=$2 & done; wait
}
A=slick_rink,battery_thieves,trace_race,sock_bop,lava_carpet,shelf_scramble,high_tide
B=slipper_derby,laser_hop,bedroom_dash,biscuit_tower,snack_stack,card_flip
C=hot_core,toy_traffic,brick_breach,tumble_room,clone_audit,rollaway,blaster_coaster
D=one_putt,big_catch,lights_out,bath_crossing,memory_maze,paper_pilots
# The host vanishes, politely or not.
gone() { # number, how, game
	copy gone$1-diehost --role=diehost --how=$2 --friends=1 --port=2513$1 --games=$3 & copy gone$1-lonely --role=lonely --port=2513$1 --games=$3 & wait
}
# A friend's program is killed, started again, and gets back in.
killed() {
	copy killed-host --role=host --how=wait-new --friends=2 --port=25133 --games=card_flip,sock_bop &
	copy killed-friend --role=friend --port=25133 --games=card_flip,sock_bop &
	copy killed-victim --role=victim --how=kill --port=25133 --games=card_flip; copy killed-again --role=friend --port=25133 --games=sock_bop & wait
}
# A bad connection: 120 ms, very uneven, 6 of 100 packets lost.
storm() {
	GAMES=trace_race,snack_stack,big_catch,bath_crossing
	if [ -n "$ROOMS" ]; then
		# The room server speaks TCP: nothing gets lost, but things wait in line (120 ms, uneven, a hiccup of 0.4 s now and then).
		python "$PROJECT/tests/tcp_slow.py" 25234 "${ROOMS##*:}" 60 40 1 90 > "$LOGS/storm.txt" 2>&1 & STORM=$!
		copy storm-host --role=host --friends=1 --port=25134 --games=$GAMES & HOST=$!
		VIA="--room-server=ws://127.0.0.1:25234 --rooms=$(cygpath -m "$LOGS")"
		copy storm-friend --role=friend --port=25134 --games=$GAMES
	else
		python "$PROJECT/tests/udp_storm.py" 25234 25134 120 60 6 100 > "$LOGS/storm.txt" 2>&1 & STORM=$!
		copy storm-host --role=host --friends=1 --port=25134 --games=$GAMES & HOST=$!
		copy storm-friend --role=friend --port=25134 --join-port=25234 --games=$GAMES
	fi
	wait $HOST; kill $STORM 2>/dev/null
}
# Four rows next to each other, so never more than 16 copies of the game. All at once were 35 of them: the PC had 0.01 GB left.
# Parties 5 and 6 are the boards: people leave while one is on the screen, and while everybody is in a minigame.
(party 1 $A; party 5 big_little_house,big_little_house; duel 5 big_little_house; gone 1 quit hot_core) &
(party 2 $B; party 6 great_bedroom; duel 6 great_bedroom; gone 2 kill slick_rink) &
(party 3 $C; duel 3 $C; duel 1 $A; killed) &
(party 4 $D; duel 4 $D; duel 2 $B; (storm)) &
wait
rm -f "$LOGS/killed-victim.log"  # that one was meant to die
grep -E "FAIL|that took|ended with code" "$LOGS"/*.log | sed 's|.*/||'
grep -E "SCRIPT ERROR|is_inside_tree|previously freed" "$LOGS"/*.log | sed 's|.*/||' | sort | uniq -c | sort -rn | head -20
BAD=0
for LOG in "$LOGS"/*.log; do grep -q "RESULT: ALL PASSED" "$LOG" || { echo "NOT GOOD: $(basename "$LOG" .log)"; BAD=1; }; done
grep -qE "SCRIPT ERROR|is_inside_tree|previously freed" "$LOGS"/*.log && BAD=1
echo "$(cat "$LOGS"/*.log | grep -c "PASS ") checks passed ($KIND, seed $SEED)"
[ $BAD -eq 0 ] && { echo "CHAOS: ALL PASSED"; rm -rf "${LOGS:?}"; } || echo "CHAOS: FAILED, logs in $LOGS"
exit $BAD
