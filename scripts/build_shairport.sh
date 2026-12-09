#!/usr/bin/env bash
set -e

TOOLCHAIN_BIN="$HOME/ios-toolchain/cctools-port/usage_examples/ios_toolchain/target/bin"
export PATH="$TOOLCHAIN_BIN:$PATH"
DEPS="$HOME/ios-deps"

export CC="arm-apple-darwin11-clang"
export CXX="arm-apple-darwin11-clang++"
export AR="arm-apple-darwin11-ar"
export RANLIB="arm-apple-darwin11-ranlib"
export STRIP="arm-apple-darwin11-strip"
export PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig"
export PKG_CONFIG_PATH=""
export CFLAGS="-O2 -arch armv6 -miphoneos-version-min=3.1 -include /mnt/c/Users/simon/Downloads/iPodAirPlay/scripts/ios_compat.h -I$DEPS/include"
export CPPFLAGS="-I$DEPS/include"
export LDFLAGS="-arch armv6 -miphoneos-version-min=3.1 -L$DEPS/lib"
export LIBS="-lmbedtls -lmbedx509 -lmbedcrypto -liconv -lobjc"

ROOT="/mnt/c/Users/simon/Downloads/iPodAirPlay"
SRC="$ROOT/vendor/shairport-sync"
if [ ! -d "$SRC" ]; then
  mkdir -p "$ROOT/vendor"
  git clone --depth 1 https://github.com/mikebrady/shairport-sync.git "$SRC"
  git -C "$SRC" apply "$ROOT/patches/shairport-sync-ios313.patch"
fi
BUILD="$HOME/shairport-sync-build"
rm -rf "$BUILD"
cp -r "$SRC" "$BUILD"
cd "$BUILD"

autoreconf -fi
./configure \
  --host=arm-apple-darwin11 \
  --with-os=darwin \
  --with-dns_sd \
  --with-ssl=mbedtls \
  --with-coreaudio \
  --with-metadata \
  --without-ffmpeg \
  --with-hammerton \
  --without-configfiles

make -j$(nproc) CXX="arm-apple-darwin11-clang"
ldid -S shairport-sync
file shairport-sync
mkdir -p /mnt/c/Users/simon/Downloads/iPodAirPlay/build
cp shairport-sync /mnt/c/Users/simon/Downloads/iPodAirPlay/build/shairport-sync
