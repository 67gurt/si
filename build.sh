#!/bin/bash
export SRC="$1"
TOOLS="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CXX="$TOOLS/aarch64-linux-android24-clang++"
export CC="$TOOLS/aarch64-linux-android24-clang"
rm -rf shim logs obj
mkdir -p shim logs obj
python3 -I patch.py "$SRC" || exit 1
python3 -I casefix.py "$SRC"

one() {
    f="$1"
    mapfile -t incs < includes.txt
    name="$(echo "${f#$SRC/}" | tr '/' '_')"
    log="logs/$name.log"
    case "$f" in
        "$SRC"/zlib/*.c)
            if "$CC" -c -O1 -fPIC -w -include unistd.h -I"$SRC/zlib" "$f" -o "obj/$name.o" > "$log" 2>&1; then echo "ok $f"; else echo "fail $f"; fi
            return ;;
    esac
    compile() {
        "$CXX" -c -O1 -fPIC -x c++ -std="$1" -fexceptions -frtti -w -fdeclspec -fno-caret-diagnostics -ferror-limit=10 \
            -DANDROID -DROBLOX_BOOST_CONFIGS -DBOOST_NO_CXX11_HDR_TUPLE -DBOOST_NO_CXX11_ALLOCATOR \
            -include compat/force.h -Icompat -Ishim "${incs[@]}" -I"$PWD/sdl/include" -I"$PWD/curl/include" \
            -I"$PWD/openssl/include" -isystem "$PWD/boost_1_56_0" "$f" -o "obj/$name.o" > "$log" 2>&1
    }
    if compile gnu++11 || compile gnu++98; then echo "ok $f"; else echo "fail $f"; fi
}
export -f one

{
    find "$SRC"/Base "$SRC"/App "$SRC"/App.BulletPhysics "$SRC"/Network "$SRC"/Rendering "$SRC"/CSG "$SRC"/ClientBase "$SRC"/Log jni -name '*.cpp'
    find "$SRC"/ThirdParty/libwebm -name '*.cpp'
    find "$SRC"/App/Lua-5.1.4/src -name '*.c' ! -name 'lua.c' ! -name 'luac.c' ! -name 'print.c'
    find "$SRC"/zlib -maxdepth 1 -name '*.c'
} | grep -viE '/(D3D9|D3D11|Gxm|VrApi|Win32|Windows|Xbox|durango|iOS|Mac|UnitTest)[^/]*/|Win32\.cpp$|GearVRGL|D3D|ShaderCompiler|BulletMultiThreaded' \
  | grep -vE '/(Darwin|UWP|WinRT|Win|Samples|LibOVR|win)/|/cat/src/|_Windows|_OSX|glew|/\._|/(CrashReporter|NetPmc|ProgramMemoryChecker|HardwareInfo|FileList)\.cpp$|/script/LuaVM(Dummy|Server)\.cpp$|/Base/rbx/Crypt\.cpp$' \
  | sort | xargs -P "$(nproc)" -I{} bash -c 'one "$@"' _ {} > results.txt

"$CXX" -shared -o libbetter16.so obj/*.o -static-libstdc++ -lGLESv2 -lGLESv3 -lEGL -llog -landroid \
    -Wl,--no-undefined -Wl,--no-dependent-libraries -Wl,--error-limit=0 -Wl,--demangle > link.log 2>&1
linked=$?

{
    echo "built: $(grep -c '^ok' results.txt)  failed: $(grep -c '^fail' results.txt)  linked: $linked"
    grep '^fail' results.txt | head -40
    for l in logs/*.log; do grep -m1 -o "error: .*" "$l"; done | sort | uniq -c | sort -rn | head -20
    echo
    echo "duplicate symbols: $(grep -c 'duplicate symbol' link.log)"
    grep 'duplicate symbol' link.log | head -20
    echo
    echo "undefined symbols: $(grep -c 'undefined symbol' link.log)"
    grep -o 'undefined symbol: .*' link.log | sed 's/undefined symbol: //; s/vtable for //; s/typeinfo for //; s/(.*//; s/<.*//' \
        | awk -F'::' '{ if (NF > 2) print $1"::"$2; else if (NF == 2) print $1; else { split($0, p, "_"); print p[1]"_*" } }' \
        | sort | uniq -c | sort -rn | head -60
    echo
    grep -v '^>>>' link.log | grep -v 'undefined symbol' | head -10
} > summary.txt
cat logs/*.log > probe.log
