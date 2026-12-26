# The way through the game for try_android.sh, which gives us tap, hold, shoot and check.
tap 300 366; sleep "${LOAD:-30}"; shoot 2-lobby
hold 200 580 330 580 2500 & sleep 1.5; shoot 3-thumb; wait; sleep 2
tap -108 616; sleep 0.4; shoot 4-jump
adb shell input keyevent 4; sleep 6; shoot 5-back-opens-the-menu
adb shell input keyevent 4; sleep 6; shoot 5b-back-again-closes-it
tap -455 40; sleep 5; tap 800 368; sleep 10; shoot 6-choose-games
tap 1292 588; sleep 40; shoot 7-how-to-play
tap 800 660; sleep 30; shoot 8-game
adb shell input keyevent 3; sleep 5; adb shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; sleep 10
alive; check $? "it is still there after a look at the home screen"
shoot 9-back-again
adb shell dumpsys meminfo "$APP" | grep -E "TOTAL PSS" | head -1
# A second start (everything is quicker now), and a real room on our own server.
adb shell am force-stop "$APP"; sleep 2
adb shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; sleep 30
tap 300 456; sleep 35; shoot 10-room
tap 800 330; sleep 8; shoot 11-letters
