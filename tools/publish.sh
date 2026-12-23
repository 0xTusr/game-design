#!/bin/sh
# Puts the current version on GitHub: the commit, a tag, and a release with the zip for friends.
# Usage: sh tools/publish.sh "What is new in this version"
# Before: raise config/version, run the tests, `sh tools/build.sh`, commit. Needs `gh auth login` once.
# The repository is made PRIVATE the first time; the founder decides if it ever becomes public.
set -e
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)"
ZIP="D:/ProjectParty/builds/ProjectParty-$VERSION.zip"
gh auth status > /dev/null 2>&1 || { echo "Not logged in. Run: gh auth login --web"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "There are uncommitted changes. Commit first."; exit 1; }
[ -f "$ZIP" ] || { echo "No build of $VERSION yet. Run: sh tools/build.sh"; exit 1; }
git remote get-url origin > /dev/null 2>&1 || gh repo create game-design --private --source=. --remote=origin
git rev-parse "v$VERSION" > /dev/null 2>&1 || git tag -a "v$VERSION" -m "Version $VERSION"
git push -u origin main
git push origin "v$VERSION"
gh release view "v$VERSION" > /dev/null 2>&1 || gh release create "v$VERSION" "$ZIP" --title "Project Party $VERSION" --notes "${1:-Version $VERSION}"
gh release view "v$VERSION" --json url,isDraft,assets --jq '.url, (.assets[] | .name + "  " + (.size|tostring) + " bytes")'
