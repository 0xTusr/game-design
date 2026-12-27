#!/bin/sh
# Plays with the app on a pretend phone (Android emulator on GitHub) with nothing but taps. Pictures go to android-try/, look at them.
#   sh tools/build/try_android.sh try.apk
APP=io.github.x0tusr.partyinvaders
INTO=android-try; mkdir -p "$INTO"
BAD=0
check() { if [ "$1" = 0 ]; then echo "PASS: $2"; else echo "FAIL: $2"; BAD=1; fi; }
shoot() { adb exec-out screencap -p > "$INTO/$1.png"; }
# As a tap on its icon does. (Not with "monkey": that gives up on a phone without keys.)
start() { adb shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n $APP/com.godot.game.GodotAppLauncher > /dev/null; }
alive() { [ -n "$(adb shell pidof $APP | tr -d '\r')" ]; }
# Where to tap, in the 720 lines the game draws in (x counts from the left, a minus from the right).
SIZE="$(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+')"
A="${SIZE%x*}"; B="${SIZE#*x}"; if [ "$A" -gt "$B" ]; then W=$A; H=$B; else W=$B; H=$A; fi
at() { awk -v v="$1" -v h="$H" -v w="$W" 'BEGIN { p = v * h / 720; if (v < 0) p += w; printf "%d", p }'; }
tap() { adb shell input tap "$(at "$1")" "$(at "$2")"; }
hold() { adb shell input swipe "$(at "$1")" "$(at "$2")" "$(at "$3")" "$(at "$4")" "$5"; }

adb install -r "$1" > /dev/null; check $? "it can be installed"
# Opened in the very second Android finishes its own start (BOOT_COMPLETED, unlocking), the app was closed and started again in the
# middle of loading, which Godot does not survive (once in five runs, 2026-12-26). So wait until the phone has settled.
for i in $(seq 1 40); do [ -n "$(adb shell getprop gsm.sim.operator.numeric | tr -d '\r,')" ] && break; sleep 2; done; sleep 20
# The emulator always has a keyboard plugged in, and then no letters come up on the screen: take it out.
adb root > /dev/null; sleep 4; adb wait-for-device
for D in $(adb shell ls /dev/input | tr -d '\r'); do adb shell getevent -lp "/dev/input/$D" 2>/dev/null | grep -q KEY_Q && adb shell rm "/dev/input/$D"; done; sleep 2
adb logcat -c
start
for i in $(seq 1 90); do adb logcat -d -s godot | grep -qi "OpenGL API" && break; sleep 2; done
sleep "${WARM:-45}"  # without a graphics card everything takes long
alive; check $? "it starts and keeps running"
shoot 01-menu
[ $BAD = 0 ] || { adb logcat -d > "$INTO/everything.log"; exit 1; }  # no use tapping on the home screen
. "$(dirname "$0")/try_android_taps.sh"
adb logcat -d > "$INTO/everything.log"
grep -E " godot *:|AndroidRuntime|libc *:|DEBUG *:" "$INTO/everything.log" > "$INTO/game.log"
! grep -qE "SCRIPT ERROR|SHADER ERROR|linking failed|failed to compile|FATAL EXCEPTION|Fatal signal" "$INTO/game.log"; check $? "no errors"
grep -E "OpenGL API" "$INTO/game.log"
grep -E "SCRIPT ERROR|SHADER ERROR|FATAL|Fatal signal|ERROR|exceed" "$INTO/game.log" | head -30
# Every step shows something else; a white screen (it happened on the first day) is a tiny file.
[ "$(ls "$INTO"/*.png | wc -l)" = "$(md5sum "$INTO"/*.png | cut -c1-32 | sort -u | wc -l)" ]; check $? "every picture is different"
[ -z "$(find "$INTO" -name '*.png' -size -30k)" ]; check $? "no picture is empty"
exit $BAD
