# Playing with friends who live somewhere else

The host's PC runs the game. Friends connect to it through **Tailscale**, a free private network, so nobody has
to open ports on a router. Installed on the founder's PC on 2026-12-22 and signed in.

## Once per friend

1. **You:** open https://login.tailscale.com/admin/machines, find this PC, choose **Share**, and send the friend the link.
   Treat the link like a password.
2. **Friend:** opens the link, signs in (own free account), installs Tailscale and leaves it on.
3. **You:** send the friend `D:\ProjectParty\builds\ProjectParty-<version>.zip` (about 88 MB, for example through Google Drive).
   They unzip it and start `ProjectParty.exe`. A note for them is inside.

Sharing gives them this one PC and nothing else on your network. They cannot see your other devices.

## Every time

1. Both have Tailscale on.
2. **You:** menu, Play online with friends, check the password, Host. The card top right shows the address and password.
   Press **C** to copy both as one message.
3. **Friend:** menu, Play online with friends, pastes the message into the address box, Join.
4. To put someone out: Esc, "Remove ...".

Up to eight can play. The host needs about 2.6 Mbit/s of upload for seven friends, so use a cable or good Wi-Fi with a full lobby.
The lobby must be open: nobody can join in the middle of a minigame. If you leave, the match ends for all.
The host's PC must stay on, and the game window must stay open.

## A new version

Raise `config/version` in `game/project.godot`, run `sh tools/build.sh`, send the new zip. Everybody needs the same
version (bottom right of the menu), also you: play from the same .exe you sent, or from `play.bat` with the same version.

## If it does not work

| What you see | Try |
| --- | --- |
| "Could not connect" | Tailscale on for both? Did the friend accept the share? Is the lobby open? |
| "Different versions of the game" | Send the newest zip to everybody |
| Windows says "Windows protected your PC" | Normal for a home-made game that is not signed: More info, Run anyway. Only for a file you got straight from your friend |
| "Wrong password" | Capitals and spaces do not matter, everything else does |
| "Too many wrong passwords" | Host leaves and opens the lobby again |
| The card shows a 192.168 or 10. address | Tailscale is off on your PC; that address only works on your own Wi-Fi |
| Friend cannot connect to the 100. address | Their Tailscale may show another address for your PC; use the one they see there |

## Still missing

- Not yet tried with a real friend. Tested on one PC: joining through its own Tailscale address, a right and a wrong
  password, all seventeen minigames on both sides, and removing a player.
