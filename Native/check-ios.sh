#!/bin/bash
set -eu
cd "$(dirname "$0")"
if ! xcrun --sdk iphonesimulator --show-sdk-path >/dev/null 2>&1; then
  echo "Full Xcode with iOS platform support is required. Choose it in Xcode Settings > Locations."
  exit 1
fi
xcodebuild -project LinguaLeaf.xcodeproj -scheme LinguaLeaf -configuration Debug \
 -destination 'generic/platform=iOS Simulator' -derivedDataPath Build/Simulator CODE_SIGNING_ALLOWED=NO build
