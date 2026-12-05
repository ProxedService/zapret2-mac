#!/bin/sh
# Builds Zapret2Mac.app and dist/Zapret2Mac-macOS-universal.zip
# Usage: scripts/build-app.sh [version] [github-repo owner/name]
#   needs: upstream/zapret2 (official zapret2), upstream/flowseal-win (Flowseal strategies), deps/luajit
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
VERSION=${1:-$(tr -d '[:space:]' < "$ROOT/VERSION").0}   # local builds: 1.0.0; GitHub sets the real number
REPO=${2:-}
BUILD="$ROOT/build"
APP="$BUILD/Zapret2Mac.app"
DIST="$ROOT/dist"
SDK=$(/usr/bin/xcrun --sdk macosx --show-sdk-path)
SWIFTC=$(/usr/bin/xcrun -f swiftc)

"$ROOT/scripts/build-engine.sh" "$ROOT/upstream/zapret2" "$ROOT/deps/luajit"
rm -rf "$BUILD/strategies"
python3 "$ROOT/scripts/convert-flowseal.py" "$ROOT/upstream/flowseal-win" "$BUILD/strategies"

rm -rf "$APP"
P="$APP/Contents/Resources/Payload"
mkdir -p "$APP/Contents/MacOS" "$P/bin" "$P/lua"
for ARCH in arm64 x86_64; do
    "$SWIFTC" -O -parse-as-library -sdk "$SDK" -target $ARCH-apple-macos14.0 -framework AppKit \
        "$ROOT/macos/App/Zapret2MacApp.swift" -o "$BUILD/Zapret2Mac-$ARCH"
done
lipo -create -output "$APP/Contents/MacOS/Zapret2Mac" "$BUILD/Zapret2Mac-arm64" "$BUILD/Zapret2Mac-x86_64"
cp "$ROOT/macos/icon/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
sed -e "s|@VERSION@|$VERSION|g" -e "s|@REPO@|$REPO|g" "$ROOT/macos/Info.plist" > "$APP/Contents/Info.plist"

cp "$ROOT"/macos/Payload/* "$P/"
cp "$BUILD/engine/nfqws2" "$P/bin/nfqws2"
cp "$BUILD/engine/zapret2-version.txt" "$P/"
cp "$BUILD"/engine/lua/*.lua "$P/lua/"          # zapret-lib / zapret-antidpi from official zapret2
cp "$BUILD"/strategies/lua/*.lua "$P/lua/"      # blobs.lua and extras from Flowseal
cp "$BUILD"/strategies/bin/*.bin "$P/bin/"
cp -R "$BUILD/strategies/strategies" "$P/strategies"
cp "$BUILD/strategies/strategies.tsv" "$P/"
[ -f "$BUILD/strategies/targets.txt" ] && cp "$BUILD/strategies/targets.txt" "$P/" || cp "$ROOT/macos/targets-default.txt" "$P/targets.txt"
cp -R "$BUILD/strategies/default-lists" "$P/default-lists"
cp "$ROOT"/macos/user-lists/*.txt "$P/default-lists/"
(cd "$ROOT/upstream/flowseal-win" && git describe --tags --always 2>/dev/null || echo unknown) > "$P/strategies-version.txt"
chmod 755 "$APP/Contents/MacOS/Zapret2Mac" "$P"/*.sh "$P/bin/nfqws2"

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"
mkdir -p "$DIST"
rm -f "$DIST/Zapret2Mac-macOS-universal.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$DIST/Zapret2Mac-macOS-universal.zip"
echo "built $VERSION: $DIST/Zapret2Mac-macOS-universal.zip"
