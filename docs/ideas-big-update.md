# The next big update: the founder's list

Status: **asked for by the founder 2026-12-25, together with the friend's board idea (`ideas-friend-board-rework.md`).** The order and how the two fit
together: `PLAN-1.0.md`. This page is the list itself, unchanged, only shorter lines.

How to work on it (founder): read the scenes and scripts first, keep changes in separate parts, important numbers as `@export`. Group the changes
(lobby, shared mechanics, each minigame) so they can be looked at one by one. Before the large ones (lobby, Snack Stack, Lava Carpet, Clone Audit,
One Putt) say which files change and where the code differs from this list. List every new `@export` at the end.

## 1. Look and lobby

- **Art direction:** bedroom background and bedroom lobby from childish to teenager or young adult. Still a bright, stylized 3D cartoon.
- **Characters:** better shapes and proportions, less clunky.
- **Main lobby:** bigger; the 3 recommended games at the top go away.
- **Controls bar:** a nicer look. Change Alien and Change Color leave the main lobby and go to the Customization Hub.
- **Sub-lobbies:** instead of round buttons on the floor, 3D objects or buildings that fit the room, that you walk into. Each leads to its own sub-lobby:
  - **Board Games:** the largest, in the middle.
  - **Minigames Hub:** second. Keeps "Shuffle All Games"; "Choose Games" gets switches per game.
  - **Customization Hub:** body/alien, colour, hats.
  - **Lobby Settings:** CPUs, players, room for later settings.

## 2. All characters

- **After a hit:** you can still move fully while safe. Safe only from other players and what they set off; the world (hazards) can still hurt you.
- **Pick up and throw:** carry another player, then throw them a little forward, the way you face.

## 3. Minigames

- **Snack Stack:** a sandwich race. An ordered recipe each, a bigger map with the camera further out, gather the ingredients round the arena in order.
  Best 2 of 3 rounds. No shove. What makes you lose the stack becomes a bomb.
- **Paper Pilots:** the roll goes the way you are moving. Up is up (not inverted). No transition animation. No slowing down in every corner. Map 50% bigger.
- **Battery Thieves:** things in the surroundings that start during the match and make it harder.
- **Trace Race:** speed grows over time to 1.5x. A fading trail behind everybody, so you see the circle you are making.
- **Sock Bop:** check and tighten hitboxes. Best 2 of 3 rounds.
- **Slipper Derby:** a bigger, more immersive map, the track a little wider. Bumpers along the edges that bounce you back. Water and speed boosts in other places each lap.
- **Laser Hop:** platform 25% larger. The pillar in the middle turns. Better looking lasers. A new laser charges up visibly first.
- **Bedroom Dash:** camera further back. Course longer and wider. The balls near the end larger, so nobody can jump over them.
- **Biscuit Tower:** nicer, in the theme. Another shape than the present one (for example triangles), to be safe about copyright. 2 more layers. Pieces disappear slower.
- **Card Flip:** no swapping of cards, purely memory. The shove button flips as well. Nobody steals your match; the cards turn back instead.
- **Hot Core:** an octagon or circle with solid walls nobody can jump over or walk through. The bomb homes a little to the player it is thrown at.
  A well-timed dash sends it back. 3 more seconds before it goes off.
- **Lava Carpet:** a race: parts of the floor fall away, obstacles on the way, first at the finish wins.
- **Shelf Scramble:** boards come back faster. Check the objects, nobody may slip through them and pop out.
- **Toy Traffic:** smaller vehicles. 2 more lanes. Camera further out. Fewer normal parcels, and now and then a bigger one.
- **Brick Breach:** your own ball cannot break your own wall.
- **Tumble Room:** the safe circle clearer, and no sudden jump to a random side, so there is time to react. Objects at random places and 50% smaller.
  Other pillars every 5 seconds.
- **Clone Audit:** hide and seek: players hunt players instead of targets on the floor. Hitting the wrong one stuns you for 0.5 s and costs points.
  Who is caught is hidden from the others, without the flashing, so nobody can keep hitting them.
- **One Putt:** players go through each other and cannot hit each other. Everybody starts at the same spot. Courses like real mini golf, with slopes and
  round parts, bigger and more immersive.
- **Big Catch:** harder to catch everything. 80% less shaking. No choosing a fish; a catch depends on hitting the right strength on the bar exactly.
- **Lights Out:** a longer obstacle course. The watcher turns round gradually and visibly, so you can react. Everybody has an empty cookie jar of their own to
  fill, so it is clear that you go back and forth.
- **Bathtime Crossing:** bubbles easier to see. A larger map.
- **Memory Maze:** the path you uncover is only visible to you. Less time between rounds. 1 tile wider, no doubled blocks. Check the hitboxes of the tiles.
