#!/bin/bash
export SRC="$1"
export CXX="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang++"
rm -rf shim logs
mkdir -p shim logs
python3 -I patch.py "$SRC" || exit 1
python3 -I casefix.py "$SRC"

one() {
    f="$1"
    mapfile -t incs < includes.txt
    log="logs/$(echo "$f" | tr '/' '_').log"
    compile() {
    "$CXX" -fsyntax-only -std="$1" -fexceptions -frtti -w -fdeclspec -fno-caret-diagnostics -ferror-limit=10 \
        -DANDROID -DROBLOX_BOOST_CONFIGS -DBOOST_NO_CXX11_HDR_TUPLE -DBOOST_NO_CXX11_ALLOCATOR \
        -include compat/force.h -Icompat -Ishim "${incs[@]}" -I"$PWD/sdl/include" -I"$PWD/curl/include" -I"$PWD/openssl/include" -isystem "$PWD/boost_1_56_0" "$f" > "$log" 2>&1
    }
    if compile gnu++11 || compile gnu++98; then
        echo "ok $f"
    else
        echo "fail $f"
    fi
}
export -f one

find "$SRC"/Base "$SRC"/App "$SRC"/Network "$SRC"/Rendering "$SRC"/CSG "$SRC"/ClientBase jni -name '*.cpp' \
    | grep -viE '/(D3D9|D3D11|Gxm|VrApi|Win32|Windows|Xbox|durango|iOS|Mac|UnitTest)[^/]*/|Win32\.cpp$|GearVRGL|D3D|ShaderCompiler' \
    | grep -vE '/(Darwin|UWP|WinRT|Win|Samples|LibOVR|win)/|/cat/src/|_Windows|_OSX|glew|/\._|/(CrashReporter|NetPmc|ProgramMemoryChecker|HardwareInfo|FileList)\.cpp$' \
    | sort | xargs -P "$(nproc)" -I{} bash -c 'one "$@"' _ {} > results.txt

{
    echo "compiled: $(grep -c '^ok' results.txt)  failed: $(grep -c '^fail' results.txt)"
    echo
    echo "failed per folder:"
    grep '^fail' results.txt | sed "s|^fail $SRC/||; s|^fail ||" | cut -d/ -f1 | sort | uniq -c
    echo
    echo "missing headers (files affected):"
    grep -ho "fatal error: '[^']*' file not found" logs/*.log | sort | uniq -c | sort -rn | head -30
    echo
    echo "first error per file:"
    for l in logs/*.log; do grep -m1 -o "error: .*" "$l"; done | sort | uniq -c | sort -rn | head -40
} > summary.txt
cat logs/*.log > probe.log
cat summary.txt
