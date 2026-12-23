#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 Joshua Gourneau
#
# Test the engine and settings with no controller and no permissions. Works on a copy
# of the sources in which every event the app would send is recorded instead, so
# nothing clicks, types or scrolls on this Mac. Your own settings aren't touched.
set -euo pipefail
cd "$(dirname "$0")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cp Sources/*.swift "$T"; cp tests/engine.swift "$T/main.swift"
cd "$T"
FILES=$(ls *.swift | grep -v '^main.swift$')
perl -pi -e 's/\b(e|event)\.post\(tap: \.cghidEventTap\)/rec($1)/g; s/CGWarpMouseCursorPosition\(anchor\)/_ = anchor/;
  s/CGDisplay(Hide|Show)Cursor\(CGMainDisplayID\(\)\)/()/; s/\bprivate(\(set\))? //g; s/\bAppDelegate\.relaunch\(for: \w+\)/()/; s/HUD\.shared\.say\(/_ = (/' $FILES
swiftc -swift-version 5 -module-name EngineTests -target "$(uname -m)-apple-macos26.0" *.swift -o tests-basics
# The parts side by side. A name each, because settings are saved by program name.
cp tests-basics tests-extras; cp tests-basics tests-shared; cp tests-basics tests-setup
./tests-extras extras >extras.txt 2>&1 & extras=$!
./tests-shared shared >shared.txt 2>&1 & shared=$!
./tests-setup setup >setup.txt 2>&1 & setup=$!
./tests-basics basics || failed=1
wait $extras || failed=1
wait $shared || failed=1
wait $setup || failed=1
cat extras.txt shared.txt setup.txt
exit ${failed:-0}
