# Step 5: Minigames

Status: **26 games built, no rules locked. The newest are at the end, with their designs.** From the founder's Gemini
sessions, saved 2026-12-20. Pick the first 3 in `../QUESTIONS.md` question 23.

Shared controller for all of them: **Move + Grab/Throw + Shove/Lunge.**

## Roster (8 ideas)

| # | Name | Time | One line | Detail on file? |
| --- | --- | --- | --- | --- |
| 1 | Breach & Break | ? | 4-wall competitive brick breaker | No, one line only |
| 2 | Scrap Arena | ? | Top-down sci-fi gadget brawler | No, one line only |
| 3 | Gravity Roulette | ? | Survive inside a rotating 3D room | No, one line only |
| 4 | Clone Audit | ? | Hide in an AI crowd, social deduction plus a laser | No, one line only |
| 5 | Hot Core Potato | 45s | Physics bomb-pass | Yes |
| 6 | Space Traffic Control | 50s | Shove rivals into hover-trucks | Yes |
| 7 | Battery Thieves | 60s | Steal-and-defend base scramble | Yes |
| 8 | Floor Is Malware | 45s | Hex-drop with targeted 3x3 deletion | Yes |

Gemini's suggested first three: Breach & Break, Scrap Arena, Floor Is Malware.

## 5. Hot Core Potato (45s)
- One player starts holding an unstable, ticking Mini-Reactor. Each second you hold it your head swells and your movement gets wobblier.
- You cannot pass it by touch. You must shove or throw it at a rival. If it is caught mid-air or dodged with a lunge, it bounces off walls like a pinball and the thrower's speed resets.
- At 0, whoever holds it blasts off like a rocket.

## 6. Space Traffic Control (50s)
- Everyone stands on a narrow floating crosswalk in an alien highway while hover-trucks blast through in lanes.
- No jumping, only grabbing and shoving. Glowing VIP Packages along the road are worth bonus Credits.
- Every 10 seconds a siren blares and traffic reverses direction.

## 7. Battery Thieves (60s)
- Each player has a home base in a corner powering a beacon, starting with 3 Energy Batteries.
- Run into another base, grab a battery, carry it home. Carrying makes you 25% slower and leaves glowing footprints.
- The victim gets a red siren overhead and a lunge boost to hunt the thief down.

## 8. Floor Is Malware (45s)
- A honeycomb grid of glass tiles over a void. Running on a tile turns it blue, then yellow, then red, then it is deleted.
- Every 8 seconds, 2 random Hack Tiles spawn. First to lunge onto one deletes a 3x3 cluster under any rival they choose, with an error chime and a warning flash before it drops.

## Ideas from the founder and his friend (2026-12-20)

| # | Name (placeholder) | One line | Overlaps with |
| --- | --- | --- | --- |
| 9 | Slick Rink | Slippery, drifty ice platform, last one standing. Possible ice boulders rolling through, or the island tilts | Same "survive on a platform" slot as Floor Is Malware |
| 10 | Punch and Dodge | A brawl built on a punch and a dodge | Scrap Arena; also the natural rules for the Blue duel tile |
| 11 | Trace Race | Follow a line on a canvas to trace an image, first to finish wins | Nothing. The only non-physics game in the pool |
| 12 | Goofy Grand Prix | Small lap-based track on go-karts or silly rideables | Nothing. Needs a second, vehicle controller |

### Combined pool, grouped by what they test

- **Survive the arena:** Slick Rink (9), Floor Is Malware (8), Gravity Roulette (3)
- **Fight:** Punch and Dodge (10), Scrap Arena (2), Space Traffic Control (6)
- **Steal and carry:** Battery Thieves (7), Hot Core Potato (5)
- **Skill, no shoving:** Trace Race (11), Breach & Break (1), Clone Audit (4)
- **Vehicles:** Goofy Grand Prix (12)

Possible merges: Slick Rink plus Punch and Dodge is one game (punch rivals off
a slippery tilting island). Scrap Arena folds into Punch and Dodge.

## Notes from Claude

- **Missing detail:** ideas 1 to 4 came from an earlier Gemini message that is not in this repo. Paste it if you have it.
- **Online difficulty differs a lot.** Floor Is Malware and Battery Thieves need little precise physics and are the safest to sync online. Hot Core Potato (thrown, bouncing object) and Gravity Roulette (rotating room) lean hardest on physics staying in sync. Clone Audit needs crowd AI. This should weigh on the first-three pick.
- **Originality:** Scrap Arena and Floor Is Malware are described by comparison to existing games. Fine as genre shorthand, but each needs its own layout, rules twist and look, not a copy of the reference.

## Built in the prototype (2026-12-20, rules are proposed defaults, not locked)

Shared by all three: 4 s intro with rules on screen, then play, then results with placings and points
(4/3/2/1 for 4 players), then back to the lobby. All rules run on the host.

1. **Slick Rink Brawl (55 s).** Round ice island, very slippery, shrinks from 9 m to 5 m radius.
   After 6 s a drifting push grows (arrows on the ice show its direction). Snowballs drop in, roll, and burst on
   whoever they hit; shove one and it flies off the way you face. Off the island means out and you become a ghost; a ghost can drop snowballs from above
   (shove button, every 3 s). Last one standing wins; ranking is by who was knocked out last.
2. **Battery Thieves (60 s).** Each player has a corner base with 3 batteries. Walk over one in
   another circle to take it, up to two at a time, each 13% slower. Carry them home or throw them (grab key).
   Shoving kicks loose ones and makes a carrier spill everything. What lies in your circle is yours. A robbed player gets a red siren for 5 s and lunges with no cooldown. Most batteries in your own
   base at the end wins.
3. **Trace Race (55 s, new rules in 0.3.0).** The whole floor is cubes. Run over one and it takes your colour, also when it
   was somebody else's. Trace a closed ring of your own cubes and everything inside flips to you, unless a rival is standing
   in it. A dive paints three wide. Paint buckets drop near the player who is last and splash a patch. Most cubes wins.
   (Before 0.3.0: everyone followed the same glowing flower line. The founder found it small and thin on such a big map.)

## The friend's list (2026-12-22) and what each idea became

Every game below is one verb, uses the same buttons as everywhere else, and has its own twist so it is
not a copy of a known game. Rules and numbers are Claude's proposals, **not locked**.

| Friend's idea | Our game | Its own twist |
| --- | --- | --- |
| Slick ice platform, boulders or tilting | Slick Rink Brawl | Now does both: snowballs, and an island that tips toward whoever stands on it |
| Punch and dodge | **Sock Bop** | Dodge a punch in time: the puncher trips and your next punch is golden |
| Trace a line | Trace Race | You trace rings on a floor of cubes; cubes can be stolen |
| Karts or goofy rideables, laps | **Slipper Derby** | You ride a slipper, a duck, a rocket or a train, and can shove from the saddle |
| Keep jumping while the screen rises | **Shelf Scramble** | A giant bookcase. The leader drags the view up, ghosts drop dice |
| Floor is lava | **Lava Carpet** | Since 0.9.0 a race: six parts in a new order every time, and the carpet falls away behind you |
| Different board maps | `06-board-maps.md` | Seven worlds, one signature trick each |

### 4. Sock Bop (60 s)
- **Verb:** bop. Rolled-up socks on both hands, in a ring with the toys watching.
- Punch (shove button) winds up for a quarter second: the glove pulls back and swells. That is the warning.
- Dodge (dive button) slips through punches. A dodged puncher trips; the dodger gets one golden punch (double).
- Four hearts. Lose them and you are flattened for a moment, then back with full hearts. Nobody sits out.
- Points: 1 a hit, 2 a golden hit, 3 extra for a knock-out. Most points wins.
- Winding up slows you, and a dodge cancels your own punch, so faking works.

### 5. Lava Carpet (60 s)
- **Verb:** hop. Nine to sixteen cushions, books and blocks float on a carpet that turned to lava.
- Standing on one pushes it down, two people twice as fast. Empty ones float back up. You cannot camp.
- After 8 s, one shakes and glows, then sinks for good. One more than there are players is left at the end, always close enough to jump.
- Touch the lava: you shoot into the air, land on a free cushion and lose one of three lives.
- Out of lives: a ghost that stomps a cushion down (shove button). Last one in wins; ties go to more lives.

### 6. Shelf Scramble (70 s)
- **Verb:** climb. The view rises, slowly at first. Drop out of the bottom and you are out. A red glow along the
  bottom of the screen warns you.
- Boards can be jumped through from below. Pillows bounce you high, crackers crumble, some boards slide.
- The higher the leader is on the screen, the faster the view climbs, so leading puts pressure on the rest.
- The last 20 seconds are a sprint ("HURRY!"): the climb doubles until hardly anyone can keep up. More pillows up there.
- Shoving knocks people sideways off a board. Ghosts drop dice from the top of the view.
- Last one on screen wins. The shelf is different every time.

### 7. Slipper Derby (3 laps)
- **Verb:** race. Push the stick where you want to go; the toy turns after you and slides in corners.
- Dive button: turbo, ready again after 5 s. Jump hops over spilled milk. Shove works while riding.
- Zig-zag strips give a free boost. Leaving the track is slow. Cutting it puts you back where you left.
- First over the line wins; the rest get 10 s to finish, then places go by distance.

### The same games for 1 v 1, three and four (2026-12-22)

| Game | 1 v 1 | Three | Four |
| --- | --- | --- | --- |
| Slick Rink | 13 m ice | 16 m | 18 m |
| Battery Thieves | Two sides facing each other, 3 loose batteries in the middle | Triangle, 1 loose | Four corners |
| Trace Race | 9 x 7 cubes | 11 x 8 | 13 x 9 |
| Sock Bop | 8 m ring | 9.4 m | 10.8 m |
| Lava Carpet | 3 x 3 cushions, 3 stay | 4 x 3, 4 stay | 4 x 4, 5 stay |
| Shelf Scramble | Narrower boards, fewer second ways up | Between | Wider boards, more second ways up |
| Slipper Derby | Shorter, narrower track, 2 milk puddles | 3 puddles | Full track, 4 puddles |

### Five to eight players (0.3.0)

Every map builds itself for the exact number. In general the floor and the camera grow evenly from four to eight. What changes more than its size:

| Game | With five to eight |
| --- | --- |
| Battery Thieves | Bases on an oval, a pile of loose batteries in the middle |
| Trace Race | Up to 17 x 11 cubes, buckets come faster |
| Lava Carpet | The carpet is 7 tiles wide instead of 4 |
| Shelf Scramble | A third way up |
| Slipper Derby | Starts three wide, wider track, up to 8 puddles |
| Bedroom Dash | Course 5 or 6 lanes wide, two rows at the start, two pillows and two rulers side by side, arms that mesh |
| Biscuit Tower | One more ring of biscuits from six on |
| Snack Stack | Twice the food, a bigger mat, more bombs |
| Card Flip | Up to 8 x 5 cards, 20 different toys |
| Hot Core | Fuses up to twice as fast, so nobody waits long |
| Toy Traffic | 8 lanes instead of 6, more parcels, half the players start across the road |
| Brick Breach | A room with one wall for each player (an octagon for eight), more balls |
| Tumble Room | Pillars in a ring, always one fewer than there are players |
| Clone Audit | 22 clones on a bigger floor |

### Checked against `docs/knowledge/party-design.md`
One verb each; a warning before every danger; nobody sits out for long (Sock Bop and the Derby have no
elimination, the other two give ghosts a job); a way back (golden punch, sinking cushions, turbo).

## Ten more games (built 2026-12-22, rules and numbers are Claude's, not locked)

Asked for by the founder: a laser jump rope, a jumping obstacle course, falling floors in layers, a sandwich stacker,
a card memory game, and everything still left from the first idea list.

| Game | From idea | How it plays | Its own twist | Win |
| --- | --- | --- | --- | --- |
| **Laser Hop** | Laser jump rope | Jump the red beam, stay down for the blue one. 3 lives | The tower slows, stops and turns round | Last one in |
| **Bedroom Dash** | Obstacle course | Six parts in a new order every time: hurdles, gaps, sweepers, moving stones, pillows, balls | Checkpoints, and a 12 s last call after the first finisher | First to finish, then distance |
| **Biscuit Tower** | Falling floors, Floor Is Malware (8) | Five floors of three-cornered biscuits. First visit cracks one, the second breaks it | A star breaks the floor under a rival | Last one on the tower |
| **Snack Stack** | Sandwich stacker | Gather the food of the recipe in the right order and carry it to your own plate. Rebuilt in 0.9.0 | No shoving; bombs with a shadow blow two layers off | Best of three rounds |
| **Card Flip** | Card memory | Run onto a card and flip it, find the twin | Turn over the twin of a rival's open card and both turn back, for nobody | Most pairs |
| **Hot Core** | Hot Core Potato (5) | Shove or throw the ticking core on, in an eight-sided room. 2 or 3 lives | A dive just in time sends a thrown core back | Last one in |
| **Toy Traffic** | Space Traffic Control (6) | Grab parcels between toy cars, no jumping | A big parcel that is worth more every moment; every 10 s all traffic turns round; shove a rival under a duck to steal a parcel | Most parcels |
| **Brick Breach** | Breach & Break (1) | Guard your wall of bricks, shove the balls away | Smashed balls carry your colour, never hurt your own wall, and knock people over | Last wall, then bricks left |
| **Tumble Room** | Gravity Roulette (3) | An arrow picks which wall is "down"; the wall has pins. 3 lives | One pillar fewer than there are players, in new places every five seconds | Last one in |
| **Clone Audit** | Clone Audit (4) | Hide and seek: all players look like the 15 to 22 clones, find the real ones. Rebuilt in 0.9.0 | Found +3 / -1 and hidden for 2 s; a clone by mistake -1 and stunned; the bell makes every clone hop, you have to do it yourself | Most points |

Idea 2 (Scrap Arena) is covered by Sock Bop. With that, the first list is done.

## The five newest (built 2026-12-22 and 23, version 0.4.0)

Founder's rule (2026-12-22): **before building a mode, check it against every game we have, so nothing gets built twice.**

| Game | From the idea | Heart of it | Trouble you make | Who wins |
| --- | --- | --- | --- | --- |
| **One Putt** | Battle golf with one putt | Six holes with bends, hills, banks and bowls; everybody aims and stops a power meter at the same time, from the same tee. Rebuilt in 0.9.0 | Balls roll through each other, one nudge while rolling | Cup 5, first in 7, nearest 3/2/1, last hole double |
| **Big Catch** | Fishing, timing bar | Stop the marker at the right strength: exact hooks a big one, just good a small one or a boot. Then hit the zone to land it; one miss and it is gone | An exact cast makes your neighbours' bars tremble a little | Points; a golden whale for everybody in the last 18 s |
| **Lights Out** | Move while they are not looking | A long course to the cookies and back home to your own jar, past a giant that turns round slowly. Rebuilt in 0.9.0 | Shove somebody into the light; squeaky ducks wake the giant | Cookies in your jar, eight ends the game |
| **Bathtime Crossing** | Frogger style | Hop over rings, sponges, soap, bubbles and boats from mat to mat | Shoves, and two on a sponge sink it twice as fast | Crossings, 2 on the shining mat |
| **Memory Maze** | Path shown for five seconds | Walk the path from memory, three rounds. What you find stays lit for you alone | Shove the leader onto a wrong tile | 5/3/2/1 per round |

What changed against the design below: aims in One Putt are not shown to others; no towel pegs in the bath, a crossing is a crossing;
Lights Out has three lives, not two, because with two lives eight players were all out after 24 s; the maze tray is 8 long and 4 to 7 wide.
**Rebuilt in 0.9.0** (Snack Stack, Lava Carpet, Clone Audit, One Putt, Lights Out): what stands below about these five is how they began. How they are now: the tables above and `docs/PLAN-1.0.md`.
One Putt has a dip round the cup: without it under 1 in 100 random putts went in, now 2 to 17 (two players).

## The designs of these five (as noted before building)

### Bathtime Crossing (the founder's "frogger style" idea)

Toy Traffic already covers the road half of a crossing game, so this one is the river half, and it is a tug of war, not a solo crossing.

- **Place:** a full bathtub seen from the long side. Safe bath mats at the front and the back, five lanes of water between them.
- **What floats by:** rubber ducks (steady), sponges (sink slowly while you stand on them), soap bars (you slide), bubbles (one bounce, then they pop) and a toy boat that carries several players.
- **Goal:** carry a towel peg from one side to the other. Every crossing is a point, and the pegs are worth more on the side nobody has been to lately, so players keep meeting in the middle, coming from both sides.
- **Trouble you make:** shove somebody off their duck, or stand on the same sponge so that it sinks twice as fast. Falling in costs your peg and washes you back to the nearest mat, nobody is out.
- **The twist:** every 15 seconds somebody pulls the plug. The water runs toward the drain, all lanes bend round it and the lane order changes when the tap refills the tub.
- **Fits the rules:** jump, shove and dive as everywhere else, 60 s, most crossings wins.
- **Open question:** may you jump freely, or only hop from toy to toy? Proposal: jump freely, it feels better and the code is there (Bedroom Dash).

### One Putt (the founder's "battle golf, but just one putt" idea)

Everybody putts **at the same moment**, and there is only one putt per hole. You are the ball: the alien curls up.

- **A hole takes about 12 seconds.** 5 seconds to aim (stick = direction, hold a button = power), everybody's arrow is hidden from the others, then a count of three and all balls roll at once. Six holes make a round.
- **Balls hit each other.** A straight line to the cup is what everybody plays, so there is a pile-up right in front of it. Banking off a wall, or knocking a rival away, is the clever putt.
- **One nudge:** while rolling you get a single small push in any direction. Early to fix your line, or late to bump someone off the edge of the cup.
- **Points:** in the cup 5 (first one in 7), otherwise the nearest ball 3, the next 2, then 1. So a missed putt still counts and nobody waits.
- **Six toy holes:** a book as a ramp, the train that drives through every four seconds, a turning record player, a shoe box tunnel with two exits, a sponge that stops you dead, and a last hole where the cup itself moves. The last hole counts double.
- **For 2 to 8 players:** the start is a wide arc, the cup and the lane grow with the number of players. More players make it better, because of the crashes.
- **Open questions:** is the aim of the others hidden (proposal: yes, the surprise is the joke), and should a hard hit knock a ball back out of the cup (proposal: only on the last hole)?

### Big Catch (a friend's "fishing or timing bar" idea)

A bar with a moving marker and a lit zone: press the action button when they meet (noted twice by the founder, so this bar is the heart of the game).

- **Place:** everybody sits on the edge of the bathtub or a pillow boat with a magnet rod, all fishing in the same water, so you can see what the others are after.
- **How it plays:** press to cast; a shadow swims up; the bar appears over your own head. Hit the lit zone three times in a row to land the catch. Each hit makes the zone smaller and the marker faster, a miss lets the line slip one step back.
- **Choice:** small fish = wide zone, 1 point. Big fish = narrow zone, 4 points. An old boot looks like a big fish until the first hit. You choose the shadow you cast at.
- **Trouble you make:** two lines on the same fish start a pull, whoever hits the zone more precisely wins it. And a perfect hit (dead centre) sends a wave that shakes the bar of both neighbours.
- **The twist:** in the last 15 seconds one golden whale swims by. Everybody can hook it, it needs ten good hits from all of you together, and the points go by who gave the most.
- **Online:** the press is judged on the player's own PC against the shared clock, so a slow connection does not make you miss.

### Lights Out (a friend's "move when they are not looking" idea)

The toys are alive, but only while the child is asleep. The theme is ours (a sleepy child and a night light), no doll, no soldiers, no guards.

- **Place:** a long bedroom at night. Start in the toy box, finish at the cookie jar on the far side.
- **How it plays:** while the child snores you may run. The snoring stutters, then the child sits up and the lamp sweeps the room. Whoever still moves in the light is caught. The founder's note says: then you are **out**. Proposal: the first time you are dragged back to the last pillow line, the second time you are out and become a ghost who can blow at the others, because sitting and watching is on our "we hate this" list.
- **What counts as moving:** any speed above a small limit, so stopping takes skill: carpet stops you at once, the polished floor makes you slide on, and a jump at the wrong moment is a disaster.
- **Trouble you make:** a shove just before the light moves somebody else. That is the whole joke of the game.
- **Hide:** behind big toys you may keep moving in the light, but the way round them is longer, and there is room for one.
- **The twist:** fake wake-ups (a stutter without a look), and in the last third the child gets up and walks to the window, so the light comes from the side.
- **Win:** first to the cookie jar gets the most points; carrying a cookie home again gives a bonus, for those who dare.

### Memory Maze (the founder's idea, 2026-12-22)

A path lights up on a dark floor for five seconds, then it is gone, and you have to walk it from memory.

- **Checked against what we have:** Card Flip is about remembering *what* lies where, this one is about remembering a *way*. Biscuit Tower also drops floor tiles, but there every tile breaks sooner or later; here the right ones never do. Trace Race has tiles too, but nothing to remember.
- **Place:** a big tray of dark jelly tiles between two shelves. Start on the near shelf, goal on the far one.
- **How it plays:** the path glows tile by tile from start to goal, stays for five seconds, goes dark, GO. A right tile lights up softly under you and stays firm. A wrong one wobbles for a blink and drops you back to the start (nobody is out).
- **Why it is a party game and not a test:** everybody walks the *same* path at the same time. The brave one in front finds out, the others watch and follow, and a shove pushes the leader onto a wrong tile. So being first is a risk, and so is waiting.
- **What you may see:** tiles somebody has walked stay lit for only two seconds, so a follower has to be close, and close means in reach of a shove.
- **Three rounds:** a longer path each time (about 7, 10 and 13 tiles, with more turns). In the last round the path is shown in pieces that are never all visible together.
- **Points:** first across 5, then 3, 2, 1 for everybody else who makes it in time. The round ends 6 seconds after the first one.
- **For 2 to 8 players:** 6 tiles wide for two up to 11 for eight, and from five players on two paths that cross once, so there is no queue.
- **CPUs:** each remembers the path with a few mistakes; easy ones forget about every fourth tile, hard ones about every twentieth.

### Paper Pilots (the founder's idea, built 2026-12-24)

You sit on the board on your tile. The board gets small, the bedroom around it gets big, a paper plane folds itself under you, and the whole room is the race track.

- **Checked against what we have:** Slipper Derby is the other race, on the ground, on a track, with bumping. Here you fly, height is your fuel, and the room itself is the track. No other game has flying.
- **How it flies:** up costs speed, down gives speed. Left, right, up, down with the stick, the plane goes forward by itself.
- **Three laps, about 14 seconds each:** over the bed, through a cardboard tube, past the cat, under a hurdle of blocks, around the shelf and over a pile of books.
- **It grows on you:** in lap two the toys on strings start to swing, in the last lap the cat's paw comes down.
- **Buttons:** a dash (every 3 s) and a barrel roll (a toy on a string misses you, and a rival next to you is pushed away). Crash and you are a ball of paper for a moment, then you unfold and fly on past the thing you hit.
- **Rings:** each gives 1% speed, up to 25%. The good line through all rings is not the shortest.
- **For everybody:** who is behind gets a small tailwind (10%). The first one over the line starts a clock of 12 seconds for the others.
- **Every number** (map size, speeds, dash, roll, rings) can be changed in the scene `paper_pilots.tscn`, in the inspector.

### Changed on 2026-12-24 (founder's list)

- **Slick Rink Brawl:** snowballs come twice as often, the ice tilts twice as fast and a little steeper, two rounds of 35 seconds, then a final on smaller ice.
- **Sock Bop:** hearts, no way back from zero, two rounds and a final.
- **Battery Thieves:** whoever shoves or dashes while carrying drops everything, and the dash of the robbed one is ready at once.

### Changed on 2026-12-25 for 0.8.0 (founder's big update, first part)

- **Everywhere:** after a hit you are up again after 0.4 s and walk at full speed while no player can hit you; tape, cars, boulders and other things of the world still do. A thrown alien flies a short, clear arc the way you look. Pick up and throw now also in Shelf Scramble, Toy Traffic, Memory Maze and Brick Breach.
- **Battery Thieves:** the bench joins in: rolling tape after 12 s, a magnet that pulls batteries away from the leader after 25 s, sparks after 38 s. Each shows itself 1.3 s before.
- **Trace Race:** from normal to 1.5 times the speed over the match, and a fading ribbon shows where everybody ran.
- **Sock Bop:** best of three rounds. A punch hits what is in front of the glove, not beside it.
- **Slipper Derby:** a quarter bigger, wider, soft bumpers instead of a slow edge, and strips and milk lie elsewhere in every lap (the leader starts the new set).
- **Laser Hop:** disc a quarter larger, the tower turns, a new beam charges for 2.2 s before it burns.
- **Bedroom Dash:** a fifth longer, one lane wider, camera further back, and always ends with balls taller than anybody can jump.
- **Biscuit Tower:** iced triangles, five floors in five flavours, more time before a piece breaks.
- **Card Flip:** only memory. No swapping and no stealing, and the shove button turns a card too.
- **Paper Pilots:** starts in the room at once, half as big again, a roll goes the way you steer, no slower on the outside of a bend.

### Changed on 2026-12-25 for 0.8.1 (founder's big update, second part)

- **Hot Core:** an eight-sided room with solid walls nobody jumps over. A throw bends a little toward the one you aimed at. A dive just as the core reaches you sends it back. Every countdown is 3 s longer.
- **Shelf Scramble:** a broken cracker is back after 1.3 s (was 3). Rows are further apart and books thinner, so heads no longer stick in the board above. Rulers keep clear of other boards, and you can walk right up to the side of the bookcase.
- **Toy Traffic:** vehicles a quarter smaller, two more lanes, camera further out, about half as many parcels. A big parcel lands in the middle now and then: worth 2, and one more every 1.6 s, up to 6.
- **Brick Breach:** a ball in your own colour bounces off your own wall.
- **Tumble Room:** a dial with four quarters round the arrow, which slows down smoothly, then lies still for 0.9 s (red: down, green: safe) before anything slides. A round is exactly 5 s, and after each one the pillars stand elsewhere and the toys, half as big, drop in new places.
- **Big Catch:** no more ring to steer. You stop a marker at the right strength, and how exact you were decides what bites. Smaller zones, one miss loses the fish, trembling 80% less.
- **Bathtime Crossing:** a sixth lane and a wider bath, bubbles bright pink with a ring of foam.
- **Memory Maze:** only you see the tiles you found, and they stay lit until the round is over. One column more, no four right tiles in a square, half the pause between rounds. A wrong tile only counts when you are really on it, and then you fall for sure.

## Changed in 0.14.0 (founder's list of 2026-12-25, evening)

- **Slipper Derby:** you go forward by yourself and only steer left and right. New track: bends of 6.5 m or wider, rows of bumps, a hill and a ramp; the camera rides behind you. All numbers are exports.
- **Battery Thieves:** batteries lie spread evenly, equally far from every goal, and goals start empty. Tape rolls past batteries. The magnet only pulls loose ones.
- **Sock Bop:** players are 25% easier to hit (`hitbox_scale`), and holding your gloves up blocks a punch.
- **Shelf Scramble:** shelves are solid on every screen, not only for the host.

## Changed in 0.15.0 (founder's friend's list, 2026-12-25)

- **Teams:** every game except Clone Audit can be played two against two up to four against four, switched on per game in the picker, drawn at random. On the board an event switches it on for a round.
- **Points:** places pay 3 more for the first than for the second, and so on down; on the board 5, 2 and 1 marbles for the first three.
- **Slipper Derby:** a track twice as long, two hills and two ramps, and whoever is last drives 10% faster.
- **Card Flip:** stealing is back: flip the twin of a rival's open card and the pair is yours.
- **Bathtime Crossing, Lava Carpet:** new water and lava (`water.gdshader`, `lava.gdshader`), same rules.

Three new ones, asked for by the friend. Checked against the table above first:

| Game | Closest one we have | What is different |
| --- | --- | --- |
| **Rollaway** | Slipper Derby (a race on the ground), One Putt (you are in a ball) | One long way down, not laps; the ball has weight and rolls by the slope; open edges, and hits only bump, they never throw you off |
| **High Tide** | Slipper Derby, Paper Pilots (laps, rings) | Water with real waves that carry the boat, jumps off ramps with a dash at the right moment, rings lie on the water and in the air |
| **Blaster Coaster** | Laser Hop (duck and jump), nothing with aiming | The only shooting game: everybody rides by itself on the same rails and aims, hits in a row multiply |
