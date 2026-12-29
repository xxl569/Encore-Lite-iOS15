#!/bin/bash
# tests/mobile/RepresentableSizing.swift as a Mac Catalyst program, with the library's own sources.
set -eu
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sdk=$(xcrun --show-sdk-path)
target=arm64-apple-ios16.0-macabi
clang -target $target -isysroot "$sdk" -c shims/mobile/RepresentableTracking.c -o "$work/slots.o"
swiftc -sdk "$sdk" -target $target -F "$sdk/System/iOSSupport/System/Library/Frameworks" -I "$sdk/System/iOSSupport/usr/include" \
    -L "$sdk/System/iOSSupport/usr/lib" -D ENCORE_MOBILE -O -parse-as-library -module-name ChatGPTMessageInput \
    shims/subviews/RepresentableTracking.swift tests/mobile/RepresentableSizing.swift "$work/slots.o" -o "$work/sizing"
"$work/sizing"
