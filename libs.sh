#!/bin/bash
set -e
ROOT="$PWD"
OUT="$ROOT/deps"
TOOLS="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin"
export PATH="$TOOLS:$PATH"
mkdir -p "$OUT/lib"

cd "$ROOT/openssl"
make -j"$(nproc)" build_libs > /dev/null
cp libssl.a libcrypto.a "$OUT/lib/"

cd "$ROOT/curl"
cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_ROOT/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=24 -DBUILD_SHARED_LIBS=OFF -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF \
    -DHTTP_ONLY=ON -DCURL_USE_OPENSSL=ON -DOPENSSL_INCLUDE_DIR="$ROOT/openssl/include" \
    -DOPENSSL_CRYPTO_LIBRARY="$OUT/lib/libcrypto.a" -DOPENSSL_SSL_LIBRARY="$OUT/lib/libssl.a" \
    -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=BOTH -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=BOTH > /dev/null
cmake --build build -j"$(nproc)" > /dev/null
cp "$(find build -name 'libcurl*.a' | head -1)" "$OUT/lib/libcurl.a"

cd "$ROOT"
git clone -q --depth 1 --branch v1.9.0 https://github.com/webmproject/libvpx.git libvpx
cd libvpx
CC="$TOOLS/aarch64-linux-android24-clang" CXX="$TOOLS/aarch64-linux-android24-clang++" AR="$TOOLS/llvm-ar" \
    AS="$TOOLS/aarch64-linux-android24-clang" LD="$TOOLS/aarch64-linux-android24-clang" STRIP="$TOOLS/llvm-strip" \
    NM="$TOOLS/llvm-nm" ./configure --target=arm64-linux-gcc --enable-pic --disable-examples --disable-tools \
    --disable-docs --disable-unit-tests --disable-vp8-encoder --disable-vp9-encoder > /dev/null
make -j"$(nproc)" > /dev/null
cp libvpx.a "$OUT/lib/"
