# The way through the game for try_android.sh, which gives us tap, hold, shoot and check. Everything is slow here (8 pictures a second).
back() { adb shell input keyevent 4; sleep 14; }
start() { adb shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1; }
adb shell settings put secure show_ime_with_hard_keyboard 1
tap 300 366; sleep "${LOAD:-30}"; shoot 02-lobby
hold 200 580 330 580 2500 & sleep 1.5; shoot 03-thumb; wait; sleep 2
tap -108 616; sleep 0.4; shoot 04-jump
back; shoot 05-back-opens-the-menu
back; shoot 06-back-closes-it
tap -455 40; sleep 6; tap 800 368; sleep 10; shoot 07-choose-games
tap 1292 588; sleep 30; shoot 08-how-to-play
tap 800 600; sleep 25; shoot 09-game
adb shell input keyevent 3; sleep 5; start; sleep 15
alive; check $? "it is still there after a look at the home screen"
shoot 10-back-from-home
sleep 15; shoot 11-and-a-little-later
adb shell dumpsys meminfo "$APP" | grep -E "TOTAL PSS" | head -1
# A second start (everything is quicker now), and a real room on our own server.
adb shell am force-stop "$APP"; sleep 2
start; sleep 30
tap 300 456; sleep 25; shoot 12-room
tap 700 338; sleep 12; shoot 13-letters
