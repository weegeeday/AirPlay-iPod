#!/usr/bin/env bash
set -e

TOOLCHAIN_BIN="$HOME/ios-toolchain/cctools-port/usage_examples/ios_toolchain/target/bin"
export PATH="$TOOLCHAIN_BIN:$PATH"
export CC="arm-apple-darwin11-clang"
export CXX="arm-apple-darwin11-clang++"
export AR="arm-apple-darwin11-ar"
export RANLIB="arm-apple-darwin11-ranlib"
export STRIP="arm-apple-darwin11-strip"
export CFLAGS="-O2 -arch armv6 -miphoneos-version-min=3.1"
export LDFLAGS="-arch armv6 -miphoneos-version-min=3.1"

PREFIX="$HOME/ios-deps"
BUILD_DIR="$HOME/ios-deps-build"
mkdir -p "$PREFIX" "$BUILD_DIR"
cd "$BUILD_DIR"

# 1. mbedtls 2.28.9
if [ ! -f "$PREFIX/lib/libmbedtls.a" ]; then
  echo "=== Building mbedtls 2.28.9 ==="
  if [ ! -d mbedtls-2.28.9 ]; then
    curl -sL https://github.com/Mbed-TLS/mbedtls/archive/refs/tags/v2.28.9.tar.gz -o mbedtls.tar.gz
    tar -xzf mbedtls.tar.gz
  fi
  cd mbedtls-2.28.9
  make clean >/dev/null 2>&1 || true
  make -j$(nproc) lib CC="$CC" AR="$AR" CFLAGS="$CFLAGS -Iinclude -D_FILE_OFFSET_BITS=64"
  make install DESTDIR="$PREFIX"
  # mbedtls Makefile installs to $DESTDIR/usr/local by default; move to $PREFIX if needed
  if [ -d "$PREFIX/usr/local/lib" ]; then
    cp -rn "$PREFIX/usr/local/"* "$PREFIX/"
    rm -rf "$PREFIX/usr"
  fi
  cd "$BUILD_DIR"
fi

# 2. popt 1.19
if [ ! -f "$PREFIX/lib/libpopt.a" ]; then
  echo "=== Building popt 1.19 ==="
  if [ ! -d popt-1.19 ]; then
    curl -sL https://ftp.osuosl.org/pub/rpm/popt/releases/popt-1.x/popt-1.19.tar.gz -o popt.tar.gz
    tar -xzf popt.tar.gz
  fi
  cd popt-1.19
  ./configure --host=arm-apple-darwin11 --prefix="$PREFIX" --disable-shared --enable-static --disable-nls
  make -j$(nproc)
  make install
  cd "$BUILD_DIR"
fi

# 3. libconfig 1.7.3
if [ ! -f "$PREFIX/lib/libconfig.a" ]; then
  echo "=== Building libconfig 1.7.3 ==="
  if [ ! -d libconfig-1.7.3 ]; then
    curl -sL https://github.com/hyperrealm/libconfig/releases/download/v1.7.3/libconfig-1.7.3.tar.gz -o libconfig.tar.gz
    tar -xzf libconfig.tar.gz
  fi
  cd libconfig-1.7.3
  ./configure --host=arm-apple-darwin11 --prefix="$PREFIX" --disable-shared --enable-static --disable-cxx --disable-examples
  make -j$(nproc)
  make install
  cd "$BUILD_DIR"
fi

echo "=== Dependencies installed in $PREFIX ==="
ls -la "$PREFIX/lib"
