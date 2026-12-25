#!/bin/sh
# Builds the Mac game on this Windows PC and checks everything that can be checked without a Mac.
# Usage: sh tools/build_mac.sh     The Mac file it needs: see docs/design/10-mac-version.md
set -e
GODOT="${GODOT:-D:/tools/godot-4.7.2/bin/Godot_v4.7.2-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/game/project.godot")"
OUT="${BUILDS:-D:/ProjectParty/builds}/mac"
mkdir -p "$OUT"
"$GODOT" --headless --path "$ROOT/game" --import > /dev/null 2>&1
"$GODOT" --headless --path "$ROOT/game" --script "$ROOT/tools/build/licences.gd" -- "$OUT/LICENCES.txt" > /dev/null 2>&1
"$GODOT" --headless --path "$ROOT/game" --export-release macOS "$OUT/app.zip" > "$OUT/build.log" 2>&1
if grep -E "SCRIPT ERROR|Parse Error|export.*failed" "$OUT/build.log"; then exit 1; fi
"$(command -v python || command -v python3)" "$ROOT/tools/build/mac_zip.py" "$OUT" "$ROOT/tools/build/READ-ME-FIRST-mac.txt" "$VERSION"
