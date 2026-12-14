#!/usr/bin/env bash
# Builds Espresso.app (universal: Apple silicon + Intel) and a zip of it in ./dist
set -euo pipefail
cd "$(dirname "$0")/.."

# Universal builds need full Xcode. With only the Command Line Tools,
# build for this Mac's own chip instead.
if [ -x /Library/Developer/SharedFrameworks/XCBuild.framework/Versions/A/Support/xcbuild ] \
   || xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
  swift build -c release --arch arm64 --arch x86_64
  BIN=".build/apple/Products/Release/Espresso"
else
  echo "Full Xcode not found: building for this Mac only."
  swift build -c release
  BIN=".build/release/Espresso"
fi

APP="dist/Espresso.app"
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Espresso"
cp Resources/Info.plist "$APP/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"

# Ad-hoc signature so macOS will run it locally (no paid developer account needed)
codesign --force --deep --sign - "$APP"

ditto -c -k --keepParent "$APP" dist/Espresso.zip
echo "Built $APP and dist/Espresso.zip"
