#!/bin/sh
# Puts the current version on itch.io: the browser game, the Windows and the Mac download.
#   sh tools/itch.sh           after sh tools/web.sh deploy, because it uses the website that was just made (web/dist) and its rooms
#   sh tools/itch.sh look      only shows what would be sent
# butler is itch.io's own tool. Once: butler login, the founder clicks Authorize. The page and its text: docs/itch/page.md
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd)"
BUTLER="${BUTLER:-D:/tools/butler/butler.exe}"
PAGE="${ITCH_PAGE:-tushardev/party-invaders}"
BUILDS="${BUILDS:-D:/ProjectParty/builds}"
VERSION="$(sed -n 's/^config\/version="\([^"]*\)".*/\1/p' "$ROOT/game/project.godot")"
WINDOWS="$BUILDS/PartyInvaders-Windows-$VERSION.zip"
MAC="$BUILDS/mac/PartyInvaders-Mac-$VERSION.zip"
[ -s "$ROOT/web/domain.txt" ] || { echo "web/domain.txt is missing: the rooms are on our website."; exit 1; }
HOME_PAGE="https://$(tr -d ' \r\n' < "$ROOT/web/domain.txt")"
curl -s -m 20 "$HOME_PAGE/" | grep -q "$VERSION" || { echo "$HOME_PAGE does not have version $VERSION yet: sh tools/web.sh deploy first."; exit 1; }
for FILE in "$WINDOWS" "$MAC"; do [ -s "$FILE" ] || { echo "No $FILE: sh tools/build.sh first."; exit 1; }; done
node "$ROOT/web/itch.mjs" "$BUILDS/itch/web" "$HOME_PAGE"
[ "$1" = look ] && LOOK=--dry-run || LOOK=
send() { "$BUTLER" push $LOOK --if-changed --userversion "$VERSION" "$1" "$PAGE:$2"; }
send "$BUILDS/itch/web" web
send "$WINDOWS" windows
send "$MAC" mac
[ -n "$LOOK" ] || { "$BUTLER" status "$PAGE"; echo "On itch.io: https://$(echo "$PAGE" | sed 's#/#.itch.io/#') (version $VERSION). It may take a minute to be ready there."; }
