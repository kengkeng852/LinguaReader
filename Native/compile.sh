#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="Build/LinguaReader.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp -R Resources/* "$app/Resources/"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.lingualeaf.preview</string>
<key>CFBundleExecutable</key><string>LinguaReader</string>
<key>CFBundleName</key><string>LinguaReader</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
swiftc -target arm64-apple-macos14.0 -swift-version 5 -whole-module-optimization Vendor/Sources/ZIPFoundation/*.swift Sources/*.swift -o "$app/MacOS/LinguaReader"
codesign --force --sign - Build/LinguaReader.app
