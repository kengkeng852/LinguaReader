#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -whole-module-optimization Vendor/Sources/ZIPFoundation/*.swift Sources/Book.swift Tests/main.swift -o "$work/tests"
"$work/tests" "$1"
