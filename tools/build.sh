#!/bin/sh
# Builds the Windows game to send to friends, checks it, and zips it; then the Mac game (tools/build_mac.sh). Everything goes to drive D.
# Usage: sh tools/build.sh      Raise config/version in game/project.godot first for every build you hand out.
set -e
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/game/project.godot")"
BUILDS="${BUILDS:-D:/ProjectParty/builds}"
OUT="$BUILDS/$VERSION"  # a folder per version, so an older one may be open while building
if netstat -an | grep -q "UDP.*:24565 "; then echo "A game is hosting on this PC right now. Close that lobby first."; exit 1; fi
mkdir -p "$OUT/PartyInvaders"
cp "$ROOT/tools/build/READ-ME-FIRST.txt" "$OUT/PartyInvaders/"
"$GODOT" --headless --path "$ROOT/game" --script "$ROOT/tools/build/licences.gd" -- "$OUT/PartyInvaders/LICENCES.txt" > /dev/null 2>&1
"$GODOT" --headless --path "$ROOT/game" --export-release Windows "$OUT/PartyInvaders/PartyInvaders.exe" > "$OUT/build.log" 2>&1
grep -E "SCRIPT ERROR|Parse Error|export.*failed" "$OUT/build.log" && exit 1
python "$ROOT/tools/build/check_name.py" "$OUT/PartyInvaders/PartyInvaders.exe"

echo "== a friend joins the built game"
timeout 20 "$OUT/PartyInvaders/PartyInvaders.exe" --headless -- --host --password=BUILD1 > /dev/null 2>&1 &
sleep 4
"$GODOT" --headless --path "$ROOT/game" res://tests/build_check.tscn -- --word=build1 2>&1 | grep -E "PASS|FAIL|RESULT" | tee "$OUT/check.log"
wait || true
echo "== the built game joins"
(sleep 3; timeout 9 "$OUT/PartyInvaders/PartyInvaders.exe" --headless -- --join=127.0.0.1 --password=build2 > /dev/null 2>&1) &
"$GODOT" --headless --path "$ROOT/game" res://tests/build_check.tscn -- --role=host --word=BUILD2 2>&1 | grep -E "PASS|FAIL|RESULT" | tee -a "$OUT/check.log"
wait || true
[ "$(grep -c 'RESULT: ALL PASSED' "$OUT/check.log")" = 2 ] || { echo "NOT zipped: a check failed"; exit 1; }

ZIP="$BUILDS/PartyInvaders-Windows-$VERSION.zip"
python -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2],'PartyInvaders')" "$ZIP" "$OUT"
ls -la "$ZIP"
echo "== the Mac game"
BUILDS="$BUILDS" GODOT="$GODOT" sh "$ROOT/tools/build_mac.sh"
