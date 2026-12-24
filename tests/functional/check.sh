#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
cp ../../*.swift QA.swift Fixture.swift Fixture.plist runqa qbuild "$tmp/"
cd "$tmp"
mkdir -p PilotFixture.app/Contents/MacOS
cp Fixture.plist PilotFixture.app/Contents/Info.plist
swiftc Fixture.swift -o PilotFixture.app/Contents/MacOS/PilotFixture
./runqa
