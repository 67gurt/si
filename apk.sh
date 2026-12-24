#!/bin/bash
set -e
SRC="$1"
tools="$ANDROID_HOME/build-tools/$(ls "$ANDROID_HOME/build-tools" | sort -V | tail -1)"
jar="$ANDROID_HOME/platforms/android-34/android.jar"
rm -rf build
mkdir -p build/classes build/dex build/root/lib/arm64-v8a build/assets key
javac --release 8 -cp "$jar:$SRC/fmod/Android/fmod.jar" -d build/classes java/com/better16/client/*.java
"$tools/d8" --min-api 24 --lib "$jar" --output build/dex $(find build/classes -name '*.class') "$SRC/fmod/Android/fmod.jar"
cp -r "$SRC/content" "$SRC/shaders" build/assets/
cp -r "$SRC/PlatformContent/android" build/assets/android
rm -rf build/assets/shaders/source build/assets/shaders/*d3d*
"$tools/aapt2" link -o build/unsigned.apk -I "$jar" --manifest AndroidManifest.xml -A build/assets
"$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip" -o build/root/lib/arm64-v8a/libbetter16.so libbetter16.so
"$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang++" -shared -fPIC -O1 -static-libstdc++ -Wl,-z,max-page-size=16384 -o build/root/lib/arm64-v8a/libcatch.so early/Catch.cpp -ldl
cp "$SRC/fmod/Android/arm64-v8a/libfmod.so" build/root/lib/arm64-v8a/
cp build/dex/classes.dex build/root/
(cd build/root && zip -qr ../unsigned.apk classes.dex lib)
"$tools/zipalign" -f 4 build/unsigned.apk build/aligned.apk
[ -f key/debug.jks ] || keytool -genkeypair -keystore key/debug.jks -storepass android -keypass android -alias debug -dname CN=Debug -keyalg RSA -validity 10000
"$tools/apksigner" sign --ks key/debug.jks --ks-pass pass:android --out build/better16.apk build/aligned.apk
