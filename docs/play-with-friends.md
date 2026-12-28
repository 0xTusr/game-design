# Playing with friends who live somewhere else

Friends need only the game and your invite. When you press Host, the game asks your router (UPnP) to pass
UDP port 24565 on to your PC while the lobby is open, and takes that back when you leave.

## Every time

1. **You:** Multiplayer. That opens your lobby at once, with your password and with friends let in from anywhere (both can be changed under By address). If Windows asks about the firewall, allow it.
2. Wait a few seconds until the card at the top right says **"Works from anywhere"**. Press **C** and send the invite.
3. **Friend:** pastes the whole invite into the box on the home screen, Join.
4. To put someone out: Esc, "Remove ...".

It never opens without a password. The invite holds your home internet address: friends only. If the game crashes, the router
forgets the opening after at most 8 hours (a few routers keep it until they restart).

Up to eight can play. The host needs about 1.2 Mbit/s of upload for seven friends. The lobby must be open: nobody can join in
the middle of a minigame. If you leave, the match ends for all. Whoever drops out can come back in the lobby. Too few friends tonight? The host walks into Settings, into the ring of "ADD CPU", and presses jump.

## A new version

Everybody needs the same version (bottom right of the menu). Newest one: https://github.com/0xTusr/game-design/releases

## If it does not work

| What you see | Try |
| --- | --- |
| "No answer from ..." | The host's lobby must be open. Ask for a new invite: the address can change |
| "That address only works on the host's own Wi-Fi" | The host's card does not say "Works from anywhere" yet. Wait for it and copy the invite again |
| The card says the router does not answer or said no | Switch UPnP on in the router's settings and host again, or let another friend host |
| "Your internet provider shares one address between homes" | Nobody can reach that home from outside. Let another friend host |
| "Different versions of the game" | Everybody downloads the newest zip |
| Windows says "Windows protected your PC" | Normal for a home-made game that is not signed: More info, Run anyway. Only for a file you got straight from your friend |
| "Wrong password" | Capitals and spaces do not matter, everything else does |
| "Too many wrong passwords" | Host leaves and opens the lobby again |
