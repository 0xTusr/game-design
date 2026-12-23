#!/bin/sh
# Records the films of the how-to-play screen (game/assets/clips/*.ogv) from the real games, and with `pics` also
# the pictures for the game picker. One window, about 5 seconds a game. Needs ffmpeg.
#   sh tools/films/make.sh one_putt,big_catch [pics]
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
GAME="$(cd "$(dirname "$0")/../../game" && pwd -W 2>/dev/null || pwd)"
OUT="${FILMS_OUT:-D:/ProjectParty/films}/$(echo "$1" | cut -d, -f1)"
FPS=24
mkdir -p "$OUT" "$GAME/assets/clips"
"$GODOT" --path "$GAME" --resolution 1280x720 --write-movie "$OUT/all.avi" --fixed-fps $FPS res://tests/film.tscn -- --local "--films=$1" > "$OUT/log.txt" 2>&1
grep -E "SCRIPT ERROR" "$OUT/log.txt"
grep "^FILM" "$OUT/log.txt" | tr -d '\r' | while read -r _ NAME FROM TO; do
	START=$(awk "BEGIN{print $FROM/$FPS}"); LONG=$(awk "BEGIN{print ($TO-$FROM)/$FPS}")
	ffmpeg -nostdin -v error -y -ss "$START" -t "$LONG" -i "$OUT/all.avi" -an -vf scale=864:486:flags=lanczos -c:v libtheora -q:v 6 "$GAME/assets/clips/$NAME.ogv"
	[ "$2" = pics ] && ffmpeg -nostdin -v error -y -ss "$(awk "BEGIN{print $START+${AT:-3.5}}")" -i "$OUT/all.avi" -frames:v 1 -vf scale=480:270 -q:v 3 "$GAME/assets/game_pics/$NAME.jpg"
	echo "$NAME $(wc -c < "$GAME/assets/clips/$NAME.ogv") bytes"
done
rm -f "$OUT/all.avi"
