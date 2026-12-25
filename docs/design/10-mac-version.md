# Mac version

Status: **plays on GitHub's Mac with an M1** (2026-12-24): start screen, board and minigames look right. Steps 1, 2, 3 and 6 are done. Open: a Mac and a Windows PC in one lobby (4) and a real MacBook (5). The founder asked for it before new features. Until then Macs play in the browser, which works today.

## Can we? Yes

- Godot makes a Mac game from this Windows PC: one app for old (Intel) and new (M1 and later) Macs. [Godot docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html)
- Our own code has one Windows-minded part: `guard.gd` asks an NVIDIA tool for the temperature. A Mac has none, and the code already copes with that.
- Same online code as the Windows game, so **Mac and Windows friends can play together** by address and password. Browser rooms stay separate, as now.
- GitHub lends real Macs for free to public projects, both kinds. So every version can be tested on a Mac without owning one.

## The one catch: Apple's warning

| | Free | Apple Developer Program |
| --- | --- | --- |
| Costs | 0 | 99 USD a year |
| First start | Apple blocks it. System Settings, Privacy & Security, **Open Anyway**, once | Opens with one click |
| Good for | Us and friends | Strangers from the website |

**Proposal: start free**, with a picture guide in the zip. Pay only when strangers really download it. Nothing has to be rebuilt for that later.

## What changes in the game (Mac only, Windows stays as it is)

1. **Careful with heat.** A Mac does not tell us its temperature: start at 60 frames a second and medium sharpness. 120 only if somebody chooses it.
2. Fullscreen: F11 belongs to macOS. Alt+Enter and the menu do it; the menu must not say F11 there.
3. Very sharp Mac screens: check that `MOST_LINES` in `look.gd` holds the picture back.
4. The app is called **Party Invaders** from its first day, no old name to clean up.
5. Settings and logs: nothing to do, a built game already keeps them in the user folder, as macOS wants.

## Steps

| # | Step | Good when |
| --- | --- | --- |
| 1 | Get Godot's official Mac file (117 MB, to drive D) and add a "macOS" export | A zip comes out of `tools/build.sh` |
| 2 | The changes above | Windows tests still all pass, pictures unchanged |
| 3 | Test on GitHub's Macs, Intel and M-series: smoke test, start the real app, pictures of menu, lobby, board and a few games | Green, and the pictures look like Windows |
| 4 | Windows and Mac in one lobby | A Mac joins a Windows host, and the other way round |
| 5 | The founder tries it on a MacBook: sound, controller, fullscreen, heat after half an hour | Feels right |
| 6 | Mac zip on every GitHub release, a Mac button on the website, `docs/RELEASING.md` | Both zips on one release |

Needed from the founder: a yes to the download (step 1), one sign-in so this PC may change GitHub's test recipe (step 3), a MacBook evening (step 5).

## Built so far

- `sh tools/build_mac.sh` makes `PartyInvaders-Mac-<version>.zip` (151 MB) and checks it: both kinds of Mac, signed the free way, still marked as a program, right version.
- Godot's Mac file: `D:/tools/godot-4.7.2/mac/macos.zip`, taken out of the official 4.7.2 export templates, checksum checked.
- Mac only: always 60 frames a second, 3D picture at most 900 lines, own symbols font, no question for the NVIDIA temperature, no F11 in the menu.

- **Never use volumetric fog on a Mac**: the first build crashed at its first picture (`R32_Uint does not support usage as atomic storage image`, chip family Apple5). `Look.beams` switches it off there.
- The first start takes 40 to 90 seconds on GitHub's slow Mac, with a black window: the graphics are prepared once. Not measured on a real one.
- GitHub's Intel Mac cannot draw at all (the engine stops while starting its graphics), so Intel is not proven.
- A test that only asks "is it still open?" is not enough: the first one passed while the window showed nothing but the engine's logo. Now the log must show that a game was loaded, and somebody looks at the pictures.
- GitHub's release job builds both zips, then `tools/build/try_mac.sh` checks the signature and plays on an M-series and an Intel Mac, before anything is published. Try it without a release: push to the branch `try`.

## What we cannot know yet

- How fast it runs on a real MacBook Air (no fan). GitHub's Macs have no normal graphics card, so only step 5 shows it.
- Whether macOS asks for more than Open Anyway, for example to let other computers connect to a host.
