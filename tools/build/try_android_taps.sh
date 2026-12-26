# The way through the game for try_android.sh, which gives us tap, hold, shoot and check. Everything is slow here: without a graphics
# card a minigame gets one picture a second at this size.
back() { adb shell input keyevent 4; sleep 14; }
start() { adb shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; }
tap 300 366; sleep "${LOAD:-30}"; shoot 02-lobby
hold 200 580 330 580 2500 & sleep 1.5; shoot 03-thumb; wait; sleep 2
tap -108 616; sleep 0.4; shoot 04-jump
back; shoot 05-back-opens-the-menu
back; shoot 06-back-closes-it
tap -455 40; sleep 6; tap 800 368; sleep 10; shoot 07-choose-games
tap 1292 588; sleep 30; shoot 08-how-to-play
tap 800 600; sleep 25; shoot 09-game
adb shell dumpsys meminfo "$APP" | grep -E "TOTAL PSS" | head -1
# A second start on a small screen, so that it draws faster, and a real room on our own server.
adb shell am force-stop "$APP"; adb shell wm size 360x800; adb shell wm density 160; W=800; H=360; sleep 3
start; sleep 30
tap 300 540; sleep 8; shoot 10-letters-in-the-menu
adb shell input text QZXV; sleep 5; shoot 11-a-code-typed
back; tap 476 540; sleep 12; shoot 12-no-such-room
tap 300 456; sleep 20; shoot 13-room
tap 700 338; sleep 8; adb shell input text Zed; sleep 5; shoot 14-letters-for-the-name
back; tap 800 396; sleep 5; shoot 15-in-the-room
# To the home screen and back, as with a phone call. (At one picture a second this fails: Android takes the screen away in the middle of
# a picture, EGL_BAD_SURFACE, and it stays white. So only here, where a picture is quick.)
adb shell input keyevent 3; sleep 8; start; sleep 10
alive; check $? "it is still there after a look at the home screen"
shoot 16-back-from-home
grep_away() { adb logcat -d | grep -c "swapBuffers.*EGL_BAD_SURFACE"; }
echo "screens lost on the way: $(grep_away)"
