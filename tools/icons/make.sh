#!/bin/sh
# Pictures of toys and characters as icons for the screen: game/assets/icons/<toy>.png and face_<character>.png.
#   sh tools/icons/make.sh            all of them (one small window, 15 s)
# A new item or event? Add its toy to the list. The toys are baked finely for the picture and left coarser for the game.
G="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
FINE="item_dice2 item_dice3 item_loaded item_plane item_swap item_hand item_magnet item_coupon item_catnip item_umbrella marble trophy flags"
TOYS="$FINE banana pillow rocket die cat_awake skateboard vacuum flashlight backpack crate sneaker"
cd "$(dirname "$0")/../.." || exit 1
T="${TMPDIR:-/tmp}/party-icons"; mkdir -p "$T" game/assets/icons; rm -f "$T"/*.png
W=$(cygpath -m "$T" 2>/dev/null || echo "$T")
python tools/props/toybox.py $FINE > /dev/null && "$G" --headless --path game --import > /dev/null 2>&1
"$G" --path game --resolution 640x360 res://scenes/dev/icon_maker.tscn -- --quiet --into="$W" --toys="$(echo $TOYS | tr ' ' ',')" 2>&1 | grep -E "ERROR" | head
python tools/icons/stick.py "$W" game/assets/icons
python tools/props/toybox.py --coarse $FINE > /dev/null && "$G" --headless --path game --import > /dev/null 2>&1
