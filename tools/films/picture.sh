#!/bin/sh
# One picture out of a recording, for the game picker and for the website.
#   sh tools/films/picture.sh D:/ProjectParty/films/one_putt/all.avi 7.5 one_putt
ROOT="$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)"
ffmpeg -nostdin -v error -y -ss "$2" -i "$1" -frames:v 1 -vf scale=640:360:flags=lanczos -q:v 2 "$ROOT/game/assets/game_pics/$3.jpg"
ffmpeg -nostdin -v error -y -ss "$2" -i "$1" -frames:v 1 -vf scale=800:450:flags=lanczos -c:v libwebp -quality 82 "$ROOT/web/site/img/$3.webp"
