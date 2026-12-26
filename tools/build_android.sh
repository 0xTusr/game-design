#!/bin/sh
# Builds the Android app (an .apk that friends install themselves). Runs on GitHub (.github/workflows/release.yml), where Java and
# Google's Android tools already are; this PC has neither.
#   sh tools/build_android.sh          the app for phones, signed with our key (GitHub secrets ANDROID_KEY, ANDROID_KEY_PASSWORD)
#   sh tools/build_android.sh try      the same game for the pretend phone on GitHub, signed with a throw-away key
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(sed -n 's/^config\/version="\([^"]*\)".*/\1/p' "$ROOT/game/project.godot")"
OUT="${BUILDS:?where to put it}/android"
KIND="${1:-phone}"
PRESET="$ROOT/game/export_presets.cfg"; PROJECT="$ROOT/game/project.godot"
mkdir -p "$OUT"
# Nothing of this stays in the repository: the address of the rooms, the number of the version, the key.
cp "$PRESET" "$OUT/presets.before"; cp "$PROJECT" "$OUT/project.before"
trap 'cp "$OUT/presets.before" "$PRESET"; cp "$OUT/project.before" "$PROJECT"; rm -f "$OUT"/*.before "$OUT/key.p12"' EXIT
SITE="$(grep -oE 'https://[a-z0-9.-]+/play/' "$ROOT/README.md" | head -1 | sed 's#/play/$##')"
[ -n "$SITE" ] || { echo "README.md has no link to the browser version"; exit 1; }
sed -i "s#^website=.*#website=\"$SITE\"#" "$PROJECT"
grep -q "website=\"$SITE\"" "$PROJECT" || { echo "The address of the rooms is not in the game"; exit 1; }
CODE="$(echo "$VERSION" | awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }')"  # has to go up with every version
sed -i "s#^version/code=.*#version/code=$CODE#" "$PRESET"
if [ "$KIND" = try ]; then
	sed -i 's#^architectures/x86_64=.*#architectures/x86_64=true#; s#^architectures/arm\(.*\)=true#architectures/arm\1=false#' "$PRESET"
	ANDROID_KEY_PASSWORD="only-for-the-pretend-phone"
	rm -f "$OUT/key.p12"
	keytool -genkeypair -storetype PKCS12 -keystore "$OUT/key.p12" -storepass "$ANDROID_KEY_PASSWORD" -alias partyinvaders -keyalg RSA -keysize 2048 -validity 30 -dname "CN=Try" 2>/dev/null
	APK="$OUT/try.apk"
else
	[ -n "$ANDROID_KEY" ] && [ -n "$ANDROID_KEY_PASSWORD" ] || { echo "No key to sign with"; exit 1; }
	printf %s "$ANDROID_KEY" | base64 -d > "$OUT/key.p12"
	APK="$OUT/PartyInvaders-Android-$VERSION.apk"
fi
# Godot wants to know where Java and the Android tools are, and a key for debug builds that we never make.
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/godot"; mkdir -p "$CONFIG"
[ -f "$OUT/debug.keystore" ] || keytool -genkeypair -keystore "$OUT/debug.keystore" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -validity 30 -dname "CN=Android Debug" 2>/dev/null
cat > "$CONFIG/editor_settings-4.7.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/debug_keystore = "$OUT/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$OUT/key.p12" GODOT_ANDROID_KEYSTORE_RELEASE_USER=partyinvaders GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$ANDROID_KEY_PASSWORD"
rm -f "$APK"
"${GODOT:?}" --headless --path "$ROOT/game" --export-release Android "$APK" > "$OUT/build-$KIND.log" 2>&1 || { grep -vi password "$OUT/build-$KIND.log" | tail -40; exit 1; }
if grep -E "SCRIPT ERROR|Parse Error|export.*failed" "$OUT/build-$KIND.log"; then exit 1; fi
TOOLS="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
"$TOOLS/apksigner" verify --print-certs "$APK" | grep -E "SHA-256"
"$TOOLS/aapt2" dump badging "$APK" | grep -E "^package|native-code|launchable|targetSdk|uses-permission"
"$TOOLS/zipalign" -c -P 16 4 "$APK" && echo "aligned"
ls -la "$APK"
