#!/bin/sh
# Builds things from the studio:  sh tools/studio/run.sh curtain plant ...   One at a time, on ten of the thirty-two cores, behind everything else.
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
cd "$(dirname "$0")" || exit 1
for T in "$@"; do
	PYTHONPATH="$(pwd -W 2>/dev/null || pwd)" nice -n 15 "$B" --background --factory-startup --python-use-system-env --python "$T.py" 2>&1 | grep -E "STUDIO|Error|error|Traceback|File \"" | head -30
done
