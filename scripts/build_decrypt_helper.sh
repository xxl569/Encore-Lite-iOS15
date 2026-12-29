#!/bin/bash
# Build the vendored ipadecrypt on-device decrypt helper (see third_party/ipadecrypt-helper).
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=third_party/ipadecrypt-helper
SDK=$(xcrun --show-sdk-path)
TBDS=${ENCORE_IOS15_TBDS:-${ENCORE_IOS16_TBDS:-$(cd "$(dirname "$0")/.." && pwd)/build/ios15/ref/15.6/tbds}}
MIN_IOS=${ENCORE_MIN_IOS:-15.0}
OUT=build/decrypt
mkdir -p "$OUT"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/encore-decrypt-build.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
objs=()
for f in "$SRC"/*.c; do
  o="$tmp/$(basename "${f%.c}").o"
  clang -target "arm64-apple-ios${MIN_IOS}" -mcpu=apple-a9 -isysroot "$SDK" \
    -Wno-incompatible-sysroot -O2 -Wno-deprecated-declarations -Wno-unused-function \
    -c "$f" -o "$o"
  objs+=("$o")
done
LIBSYS="$TBDS/libSystem.B.dylib.tbd"
[ -f "$LIBSYS" ] || LIBSYS="$TBDS/usr/lib/libSystem.B.dylib.tbd"
LIBZ="$TBDS/libz.1.dylib.tbd"
[ -f "$LIBZ" ] || LIBZ="$TBDS/usr/lib/libz.1.dylib.tbd"
xcrun ld -arch arm64 -platform_version ios "$MIN_IOS" "$MIN_IOS" -o "$OUT/ipadecrypt-helper-arm64" \
  "${objs[@]}" "$LIBSYS" "$LIBZ"
ldid -S"$SRC/entitlements.plist" "$OUT/ipadecrypt-helper-arm64"
chmod 755 "$OUT/ipadecrypt-helper-arm64"
shasum -a 256 "$OUT/ipadecrypt-helper-arm64"
