# 14. Choosing: stands instead of buttons on the floor (0.16.0)

Until 0.15.0 you stood on a round button in the floor and something happened after 0.8 seconds. The words lay flat on the ground (stretched),
the picture of the board game glowed until it was white, thumbs covered it, and you opened things by walking past.

![three ways, in grey](pictures/choosing-wireframe.png)

## What we compared

| Idea | Good | Why not, or where we use it |
|---|---|---|
| Radial wheel | quick on a stick | hides the room and your friends, no pictures, fiddly with a mouse, only you see it |
| Row of cards, grid with a frame | best for many things of one kind, with a picture each | kept for the 26 games, hats, colours. Too heavy for two to four things |
| Turntable / pedestal | you see the thing itself, large | taken: the toy or picture on every stand |
| Buttons in the world | everybody sees who wants what | taken: the ring in front, position is the vote, nothing new goes over the network |

## How it works

- Every choice is a **stand**: a toy or picture on a pedestal, an upright sign with a symbol, a name and a live line ("2 now", "3 of 5 in the ring"), a painted ring in front.
- **In the ring, press jump** (Space, Cross / A, the big thumb button). The prompt under the ring shows the button of whatever you hold. Nothing opens by walking past.
- **Or click / tap it from anywhere**: a stand, a building in the hall, or the mat back. Your alien walks by itself where walking is needed (`walk_to.gd`); a key, stick or thumb takes over at once.
- **Together** (The Great Bedroom, Shuffle all, the test board): everybody in the ring, three seconds, go. The ring fills up with how many are there.
- The largest and lightest stand (gold) is what the room is for. Side things are small and dark. The test board is hardly more than a symbol.
- Colour never says something alone: every stand has a symbol, every player a shape (`marks.gd`), every team a sign.

Code: `lobby_stand.gd` (what it looks like), `PADS` in `lobby.gd` (what stands where), `tools/icons/signs.py` (the symbols).

## Thumbs

Smaller (54 and 43 instead of 74 and 56 of 720 lines), dark glass you see through until a thumb is on it, coloured edge, white sign and one word. They sit on the bow a thumb makes.
Pause has the corner top right for itself; `Phone.keep_clear(thing)` moves everything else out of that corner and away from a camera hole, in the app and in the browser.
