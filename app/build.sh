#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 Joshua Gourneau
#
# Build InputParty.app.
#
#   ./build.sh            for this Mac's chip, ad-hoc signed, for trying it here
#   ./build.sh --release  for Apple silicon and Intel, Developer ID signed, notarized and
#                         zipped for download
#
# Release needs a "Developer ID Application" certificate in the keychain and a
# notarytool keychain profile (NOTARY_PROFILE, default "AuroraGlass").
set -euo pipefail
cd "$(dirname "$0")"

APP="build/InputParty.app"
BIN="$APP/Contents/MacOS/InputParty"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/AppIcon.iconset
cp Info.plist "$APP/Contents/"

# App icon. icon/icon.svg is the artwork; icon-1024.png is that, rendered in a browser.
for s in 16 32 128 256 512; do
  sips -z $s $s icon/icon-1024.png --out "build/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) icon/icon-1024.png --out "build/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

if [ "${1:-}" != "--release" ]; then
  swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos26.0" Sources/*.swift -o "$BIN"
  codesign --force --sign - "$APP"
  echo "built $APP (ad-hoc signed)"
  exit 0
fi

# Both chips at once.
swiftc -O -swift-version 5 -target arm64-apple-macos26.0 Sources/*.swift -o build/InputParty-arm64 & arm=$!
swiftc -O -swift-version 5 -target x86_64-apple-macos26.0 Sources/*.swift -o build/InputParty-x86_64
wait $arm
lipo -create build/InputParty-arm64 build/InputParty-x86_64 -output "$BIN"
rm build/InputParty-*

IDENTITY=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)
codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"

ZIP="build/InputParty.zip"
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "${NOTARY_PROFILE:-AuroraGlass}" --wait
xcrun stapler staple "$APP"
rm "$ZIP" && ditto -c -k --keepParent "$APP" "$ZIP"   # re-zip with the stapled ticket
spctl --assess --type execute --verbose "$APP"
echo "release ready: $ZIP"
