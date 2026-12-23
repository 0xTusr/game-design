# Playing with friends who live somewhere else

**Since 0.3.2 friends need only the game and your invite.** When you press Host, the game asks your router (UPnP) to pass
UDP port 24565 on to your PC while the lobby is open, and takes that back when you leave. Checked on the founder's router on
2026-12-22: it answers, and it has an outside address of its own.

1. **You:** Play online with friends, "Friends can join from anywhere" on, Host. If Windows asks about the firewall, allow it.
   After a few seconds the card shows an address that does not start with 100, 192.168 or 10. Press **C**, send it.
2. **Friend:** the same version of the game, pastes the invite, Join.

It never opens without a password. The invite holds your home internet address: friends only. If the game crashes, the router
forgets the opening after at most 8 hours (a few routers keep it until they restart).

If the card says that your router refused, use Tailscale, as below.

# The other way: Tailscale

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
| "No answer from 100...", or endless "Connecting" before 0.3.1 | Almost always: the friend has not accepted your share link, or Tailscale is off on their PC. Check on yours: `tailscale status` must list the friend's PC. Only your own PC in the list means nobody is connected to you yet (happened 2026-12-22) |
| "Tailscale is not on on this PC" | The friend installs Tailscale, signs in with the account that accepted the link, switches it on |
| "Different versions of the game" | Send the newest zip to everybody |
| Windows says "Windows protected your PC" | Normal for a home-made game that is not signed: More info, Run anyway. Only for a file you got straight from your friend |
| "Wrong password" | Capitals and spaces do not matter, everything else does |
| "Too many wrong passwords" | Host leaves and opens the lobby again |
| The card shows a 192.168 or 10. address | Tailscale is off on your PC; that address only works on your own Wi-Fi |
| Friend cannot connect to the 100. address | Their Tailscale may show another address for your PC; use the one they see there |

## Still missing

- The direct way is tested with a pretend router, not yet with a real friend from outside.
- Not yet tried with a real friend. Tested on one PC: joining through its own Tailscale address, a right and a wrong
  password, all seventeen minigames on both sides, and removing a player.
