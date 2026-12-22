#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 Joshua Gourneau
#
# Try a change on this Mac: build, sign with the Developer ID (so macOS keeps the
# app's Input Monitoring and Accessibility permissions, which an ad-hoc build would
# lose), quit the running copy, put the new one in /Applications and open it.
# Not notarized: for this Mac only. Releases still go through build.sh --release.
set -euo pipefail
cd "$(dirname "$0")"
./build.sh >/dev/null
APP="build/InputParty.app"
DEST="/Applications/InputParty.app"
IDENTITY=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)
[ -n "$IDENTITY" ] || { echo "no Developer ID Application certificate in the keychain" >&2; exit 1; }
codesign --force --options runtime --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"

# Quit nicely (it puts the dongle back and lets go of the pointer), then make sure.
osascript -e 'tell application id "com.gourneau.ProteusMac" to quit' >/dev/null 2>&1 || true
running() { pgrep -x InputParty >/dev/null || pgrep -x ProteusMac >/dev/null; }   # (its name up to 1.15)
for _ in $(seq 20); do running || break; sleep 0.25; done
pkill -x InputParty 2>/dev/null || true
pkill -x ProteusMac 2>/dev/null || true

rm -rf "$DEST" "/Applications/Proteus Mac.app"
ditto "$APP" "$DEST"
open "$DEST"
echo "installed and opened $DEST ($(git -C .. rev-parse --short HEAD)$(git -C .. diff --quiet -- Sources || echo '+changes'))"
