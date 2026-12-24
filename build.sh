#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out=${DECK_BUILD_DIR:-release}
mkdir -p "$out"
app="$out/Deck.app"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
cp -X Deck.icns Menu.png "$app/Contents/Resources/"
for arch in arm64 x86_64; do
  swiftc -target "$arch-apple-macosx14.0" -swift-version 5 -O main.swift Preferences.swift Search.swift Sidebar.swift Thumbnails.swift Modes.swift Trackpad.swift Service.swift -o "$out/$arch"
done
lipo -create "$out/arm64" "$out/x86_64" -output "$app/Contents/MacOS/Deck"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.deckwindow.switcher</string>
<key>CFBundleExecutable</key><string>Deck</string>
<key>CFBundleIconFile</key><string>Deck.icns</string>
<key>CFBundleName</key><string>Deck</string>
<key>CFBundleDisplayName</key><string>Deck</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>32</string>
<key>CFBundleShortVersionString</key><string>1.0.14</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
xattr -d com.apple.FinderInfo "$app" 2>/dev/null || true
if [[ -n "${DECK_SIGN_IDENTITY:-}" ]]; then
  codesign --force --options runtime --timestamp -s "$DECK_SIGN_IDENTITY" "$app"
else
  codesign --force -s - "$app"
fi
codesign --verify --strict --all-architectures "$app"
archs=$(lipo -archs "$app/Contents/MacOS/Deck")
for arch in arm64 x86_64; do
  grep -qw "$arch" <<< "$archs"
done
