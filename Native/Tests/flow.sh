#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p Build/Test
cp Resources/*.json Build/Test/
swiftc -D LEAF_TEST -target arm64-apple-macos14.0 -whole-module-optimization Vendor/Sources/ZIPFoundation/*.swift Sources/*.swift Tests/Flow.swift -o Build/Test/flow
Build/Test/flow
