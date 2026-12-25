#!/bin/sh
# Records the films of the how-to-play screen (game/assets/clips/*.ogv) from the real games, and with `pics` also
# the pictures for the game picker and the website. One window, about 10 seconds a game. Needs ffmpeg.
#   sh tools/films/make.sh one_putt,big_catch [pics]
#   AT=5 sh tools/films/make.sh one_putt pics     the picture from second 5 of the film
#   Q=4: a smaller file, for games where the whole picture moves (paper_pilots)
#   KEEP=1: the recording stays, so tools/films/picture.sh can take another moment out of it
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
GAME="$(cd "$(dirname "$0")/../../game" && pwd -W 2>/dev/null || pwd)"
OUT="${FILMS_OUT:-D:/ProjectParty/films}/$(echo "$1" | cut -d, -f1)"
FPS=24
mkdir -p "$OUT" "$GAME/assets/clips"
rm -f "$OUT/starts.txt"
# Drawn at 1920 x 1080 and made smaller afterwards: sharp, without jagged edges. Only the project's own size counts for a movie.
trap 'rm -f "$GAME/override.cfg"' EXIT
printf '[display]\n\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\n\n[editor]\n\nmovie_writer/mjpeg_quality=0.97\n' > "$GAME/override.cfg"
"$GODOT" --path "$GAME" --write-movie "$OUT/all.avi" --fixed-fps $FPS res://tests/film.tscn -- --local "--films=$1" > "$OUT/log.txt" 2>&1
grep -E "SCRIPT ERROR" "$OUT/log.txt"
grep "^FILM" "$OUT/log.txt" | tr -d '\r' | while read -r _ NAME FROM TO; do
	START=$(awk "BEGIN{print $FROM/$FPS}"); LONG=$(awk "BEGIN{print ($TO-$FROM)/$FPS}")
	ffmpeg -nostdin -v error -y -ss "$START" -t "$LONG" -i "$OUT/all.avi" -an -vf scale=1280:720:flags=lanczos -c:v libtheora -q:v ${Q:-6} "$GAME/assets/clips/$NAME.ogv"
	[ "$2" = pics ] && sh "$(dirname "$0")/picture.sh" "$OUT/all.avi" "$(awk "BEGIN{print $START+${AT:-3.5}}")" "$NAME"
	echo "$NAME $START" >> "$OUT/starts.txt"
	echo "$NAME $(wc -c < "$GAME/assets/clips/$NAME.ogv") bytes"
done
[ -n "$KEEP" ] || rm -f "$OUT/all.avi"
