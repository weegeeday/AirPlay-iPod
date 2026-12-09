#!/usr/bin/env bash
set -e

TOOLCHAIN_BIN="$HOME/ios-toolchain/cctools-port/usage_examples/ios_toolchain/target/bin"
export PATH="$TOOLCHAIN_BIN:$PATH"

SRC="/mnt/c/Users/simon/Downloads/iPodAirPlay/app"
OUT="/mnt/c/Users/simon/Downloads/iPodAirPlay/build/iPodDock.app"
rm -rf "$OUT"
mkdir -p "$OUT"

arm-apple-darwin11-clang \
  -O2 -arch armv6 -miphoneos-version-min=3.1 \
  -fobjc-abi-version=2 \
  -Wall -Wextra \
  -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore \
  "$SRC/main.m" \
  "$SRC/AppDelegate.m" \
  "$SRC/MetadataReader.m" \
  "$SRC/DACPClient.m" \
  -o "$OUT/iPodDock"

ldid -S "$OUT/iPodDock"
cp "$SRC/Info.plist" "$OUT/Info.plist"
file "$OUT/iPodDock"
ls -la "$OUT"
