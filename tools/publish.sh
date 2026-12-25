#!/bin/sh
# Puts the current version on GitHub. GitHub then tests it, builds the zip and makes the release
# (.github/workflows/release.yml, about ten minutes).
# Usage: sh tools/publish.sh
# Before: raise config/version, write docs/releases/<version>.md, sh tools/check.sh, sh tools/build.sh, commit on main.
# After, when the release is there: sh tools/web.sh deploy (the browser version). All steps: docs/RELEASING.md
set -e
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^config\/version="\([^"]*\)".*/\1/p' game/project.godot)"
[ "$(git branch --show-current)" = main ] || { echo "Versions are published from main."; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "There are uncommitted changes. Commit first."; exit 1; }
[ -f "docs/releases/$VERSION.md" ] || { echo "Write docs/releases/$VERSION.md first: what is new, for players."; exit 1; }
[ -z "$(git ls-remote --tags origin "v$VERSION")" ] || { echo "v$VERSION is on GitHub already. Raise config/version."; exit 1; }
git rev-parse "v$VERSION" > /dev/null 2>&1 || git tag -a "v$VERSION" -m "Version $VERSION"
[ "$(git rev-parse "v$VERSION^{commit}")" = "$(git rev-parse HEAD)" ] || { echo "The tag v$VERSION sits on an older commit. Look at that first."; exit 1; }
# Changes to GitHub's release job are only accepted with the sign-in of its own tool (gh auth login --scopes workflow).
if gh auth status > /dev/null 2>&1; then git -c credential.helper= -c credential.helper='!gh auth git-credential' push origin main "v$VERSION"
else git push origin main "v$VERSION"; fi
echo "Sent. Follow the build: $(git remote get-url origin | sed 's/\.git$//')/actions"
echo "NOT FINISHED YET: when the release is on GitHub, put the same version on the website: sh tools/web.sh deploy"
