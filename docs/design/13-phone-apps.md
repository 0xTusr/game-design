# iPhone and Android apps

Status: **Android app built as a file for friends** (step 2, 2026-12-26); iPhone and the stores are still a plan. Asked for by the founder. The game already plays on phones in the browser since 0.15.0 (`09-web-version.md`); no one has tried it on a real phone yet.

## Can we? Yes, both, from the same project

Godot makes an Android app and an iPhone app from the game we have. The hardest part is already there: thumbs (`touch.gd`), sideways screen, a light picture for weak graphics, and rooms with a four-letter code.

| | Android | iPhone and iPad |
| --- | --- | --- |
| Costs | 25 USD once | 99 USD **every year** |
| Built on | this PC or GitHub, both free | only a Mac with Xcode ([Godot](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_ios.html)). GitHub lends us one, as it does for the Mac version |
| Friends try it before the store | a file they install | TestFlight, Apple's test app: up to 10,000 people, a build works for 90 days ([Apple](https://developer.apple.com/help/app-store-connect/test-a-beta-version/overview-of-testflight/)) |
| Before the store opens | 12 testers, 14 days in a row ([Google](https://support.google.com/googleplay/android-developer/answer/14151465)) | Apple looks at the app |
| Technical rules today | must target Android 16; Godot 4.7.2 does ([source](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/android/java/app/config.gradle)) | Xcode 26 or later ([Apple](https://developer.apple.com/support/upcoming-requirements/)) |

**Not this way:** the website packed into an app. Apple wants more than "a repackaged website" ([rule 4.2](https://developer.apple.com/app-store/review/guidelines/)), and a real app runs better and starts without loading.

## Three things to know before paying

1. **The stores show the founder's real name.** Apple: as the seller. Google: name, country and an email address; with paid things in the app also the home address ([Google](https://support.google.com/googleplay/android-developer/answer/13628312), [Apple](https://developer.apple.com/programs/enroll/)). Only a registered company avoids that. The name was taken out of the public GitHub history on purpose, so this is the founder's decision.
2. **"Party Invaders" was never checked as a trademark**, and changing a name in a store is painful. Check before the first upload. No "Mario Party" in store texts either.
3. **Free, without purchases or a donate button in the app.** The stores have their own payment rules, and with money Google shows the home address.

## Design

- **One party for everybody:** app, iPhone, Android and browser meet in the same rooms, by code or by tapping the invite. The code for it exists (`party/website`) and is tested for app and browser.
- **The look of the browser version** (Compatibility renderer): made for weak graphics, already tuned, one look to test instead of two. Windows and Mac stay as they are.
- **Careful with heat:** never more than 60 pictures a second, start light, get finer only when it holds. A choice of 30 to save battery.
- **Versions are the real problem.** Today everybody in a room must have exactly the same version. A website changes in minutes, a store may take days. So: the website keeps the last version that is in the stores, and an invite opens the version its host plays. An app that is too old says "Update the app". Must be built before the first store release.
- **Straight lines** between players (WebRTC) work only in the browser. The app starts with the room server alone, a little slower; measure first, then decide about Godot's extra library.
- **Phone things:** letters and buttons big enough for a small screen, nothing under the notch, a call or a switch to another app must not break the evening, controllers over Bluetooth, vibration.

## Steps

| # | Step | Good when | From the founder |
| --- | --- | --- | --- |
| 0 | **Play the browser version on real phones.** One Android, one iPhone, a whole evening | We know if thumbs, letters, speed and heat are right | An evening with friends |
| 1 | Fix what step 0 shows. Rooms for app and browser together, versions side by side, phone settings | An app-like build on this PC plays a round with a browser | nothing |
| 2 | **Android app as a file for friends**, built on GitHub like the Mac version | A friend installs it and plays in one room with a browser | An Android phone |
| 3 | Google Play: account, privacy page, questions about age and data, pictures, 12 testers | 14 days are over and Google says yes | 25 USD, proof of identity, name decision, 12 people |
| 4 | **iPhone through TestFlight**, built on GitHub's Mac | A friend with an iPhone plays in one room with Android and browser | 99 USD a year, proof of identity |
| 5 | App Store, then both stores as a step in `docs/RELEASING.md` | One release reaches all places | A yes |

**Order:** Android first, because it is cheap and friends can try it without a store. Steps 0 to 2 cost nothing. After step 2 we know whether the apps deserve the 124 USD of the first year.

**Stop sign:** if a normal phone cannot hold 30 pictures a second with eight aliens after step 1, do not go to the stores; stay in the browser.

## Good to know

- Android wants to know who made an app also outside its store: since September 2026 in a few countries, everywhere from 2027 on. For hobby makers there is a free kind for a small number of devices ([Google](https://support.google.com/android-developer-console/answer/16561738)). So the file in step 2 is for friends, not for everybody.
- The signing keys must never be on GitHub in the open: they go into GitHub's secrets, with a copy kept safely by the founder. An Android key that is lost makes updates hard.
- The game looks made for children. Both stores ask for whom it is, and have stricter rules for children's apps. Answer truthfully, decide the age group before step 3.
- Aliens have names people type themselves, and friends see each other's internet address on straight lines. Both belong on the privacy page.

## How the Android app is made

- **Built on GitHub**, not on this PC: `git push origin <branch>:try-android` builds only the app and plays with it on a pretend phone (Android 14 emulator, taps only; nine minutes together). A release and the branch `try` do it as well. The app is under Artifacts of the run for 14 days; it is **not** on the release page or the website until the founder says so.
- `tools/build_android.sh`: 64 and 32 bit phones in one file of about 123 MB, Android 7 or newer, made for Android 16. It puts the address of our rooms into the game (taken from README.md) and counts the version number up.
- **The key** it is signed with: `D:/ProjectParty/keys/` on the founder's PC, and hidden in GitHub's secrets `ANDROID_KEY` and `ANDROID_KEY_PASSWORD`. Lost key = friends must remove the app before they can install a newer one. It must never be in the repository.
- **What is different on a phone:** `phone.gd` (`Phone.app` = our app, `Phone.here` = any phone, also in the browser). Never above 60 pictures a second, the picture gets lighter or finer by itself (`web_pace.gd`), thumbs from the start, buttons and stick stay clear of the camera hole, Android's way back is Esc, the page moves up when the letters come (`letter_room.gd`), vibration with the Rumble setting, no Window, By address or Quit.
- **Try it on this PC:** Godot with `--rendering-method gl_compatibility --resolution 1560x720 --path game -- --phone --touch --notch=60`.
- **App and browser together:** `node web/app_test.mjs` (with `sh tools/web.sh serve`, 20 seconds): both ways round in one room, a game together, 21 checks. The app must have the same version as the website.
- The emulator's old renderer (`-gpu swiftshader_indirect`) shows a white screen with every Godot game that uses 3D ("exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)", [godot#109550](https://github.com/godotengine/godot/issues/109550)); `-gpu lavapipe` works.
- **Leaving the app and coming back** (a call, the home screen) works on the pretend phone at 8 pictures a second, with the room still open. At 1 picture a second, in a minigame there, the screen stayed white (`EGL_BAD_SURFACE`: Android takes the screen away in the middle of a picture). Not expected on a real phone, but **not proven**: try it there first. Away for more than 15 seconds = out of the room, and if it was the host, the room closes.
- The pretend phone always has a keyboard plugged in, so no letters come up: the test removes it. Then `monkey` cannot open apps any more; `am start` can.

## Open questions for the founder

1. Is it all right that the stores show your real name? (If not: a company, or stay with the browser.)
2. Who has an Android phone and who an iPhone for step 0?

## Not known yet

Speed and heat on real phones, whether GitHub's Mac can do every step up to TestFlight for us, and how long Apple and Google take.
