#!/bin/sh
# Draws the logo and the icon again (about four minutes, a third of the processor, not the graphics card) and then
# makes every size the website needs. `sh tools/logo/make.sh sizes` skips the drawing.
ROOT="$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)"
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
OUT="${LOGO_OUT:-D:/ProjectParty/logo}"
mkdir -p "$OUT"
if [ "$1" != sizes ]; then
	export LOGO_FONT="$OUT/fredoka-700.ttf"
	LOGO_WIDTHS="$(python "$ROOT/tools/logo/font.py" "$ROOT/game/assets/fonts/Fredoka.ttf" "$LOGO_FONT")" && export LOGO_WIDTHS || exit 1
	for JOB in "logo 2400 64" "icon 1024 64"; do
		set -- $JOB
		"$BLENDER" -b --factory-startup -P "$ROOT/tools/logo/logo.py" -- "$1" "$OUT/$1.png" "$2" "$3" 2>&1 | grep -iE "error|line [0-9]|Saved"
	done
fi
[ -f "$ROOT/tools/logo/behind.jpg" ] || exit 0
python "$ROOT/tools/logo/sizes.py" "$OUT"
