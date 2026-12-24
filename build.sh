#!/bin/bash
export SRC="$1"
TOOLS="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CXX="$TOOLS/aarch64-linux-android24-clang++"
export CC="$TOOLS/aarch64-linux-android24-clang"
printf '#!/bin/sh\nexec ccache "%s" "$@"\n' "$CXX" > cxx-cached
printf '#!/bin/sh\nexec ccache "%s" "$@"\n' "$CC" > cc-cached
chmod +x cxx-cached cc-cached
export CCACHE_MAXSIZE=2G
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
        *.c)
            case "$f" in
                "$SRC"/App/Lua-5.1.4/*|"$SRC"/App/util/gpc.c) ;;
                *)
                    if ./cc-cached -c -O1 -fPIC -w -include unistd.h -DMD5_Init=rbx_MD5_Init -DMD5_Update=rbx_MD5_Update -DMD5_Final=rbx_MD5_Final -DFT2_BUILD_LIBRARY -DOPUS_BUILD -DUSE_ALLOCA -DHAVE_LRINT -DHAVE_LRINTF \
                        -Ishim "${incs[@]}" -I"$SRC/zlib" -I"$SRC/Rendering/GfxRender/freetype/include" -I"$SRC/Rendering/g3d/ijg" -I"$SRC/Rendering/g3d/include/png" \
                        -I"$SRC/ThirdParty/opus/include" -I"$SRC/ThirdParty/opus/celt" -I"$SRC/ThirdParty/opus/silk" -I"$SRC/ThirdParty/opus/silk/float" \
                        "$f" -o "obj/$name.o" > "$log" 2>&1; then echo "ok $f"; else echo "fail $f"; fi
                    return ;;
            esac ;;
    esac
    compile() {
        ./cxx-cached -c -O1 -fPIC -x c++ -std="$1" -fexceptions -frtti -w -fdeclspec -fno-caret-diagnostics -ferror-limit=10 \
            -DMD5_Init=rbx_MD5_Init -DMD5_Update=rbx_MD5_Update -DMD5_Final=rbx_MD5_Final -DANDROID -DROBLOX_BOOST_CONFIGS -DBOOST_NO_CXX11_HDR_TUPLE -DBOOST_NO_CXX11_ALLOCATOR \
            -include compat/force.h -Icompat -Ishim "${incs[@]}" -I"$PWD/sdl/include" -I"$PWD/curl/include" \
            -I"$PWD/openssl/include" -isystem "$PWD/boost_1_56_0" "$f" -o "obj/$name.o" > "$log" 2>&1
    }
    if compile gnu++11 || compile gnu++98; then echo "ok $f"; else echo "fail $f"; fi
}
export -f one

{
    find "$SRC"/Base "$SRC"/App "$SRC"/Network "$SRC"/Rendering "$SRC"/CSG "$SRC"/ClientBase "$SRC"/Log jni -name '*.cpp'
    find "$SRC"/App.BulletPhysics -name '*.cpp' ! -path '*BulletMultiThreaded*'
    find "$SRC"/ThirdParty/libwebm -name '*.cpp'
    find "$SRC"/App/Lua-5.1.4/src -name '*.c' ! -name 'lua.c' ! -name 'luac.c' ! -name 'print.c'
    find "$SRC"/zlib -maxdepth 1 -name '*.c'
    ls "$SRC"/App/util/{xxhash,md5,gpc}.c "$SRC"/App/lz4/{lz4,lz4hc}.c "$SRC"/ThirdParty/stb/stb_vorbis.c
    ls "$SRC"/ClientShared/{SimpleJSON,format_string,RobloxServicesTools,DataModelEmptySerialize}.cpp "$SRC"/ClientShared/Mobile/CookiesEngine.cpp
    ls "$SRC"/App.BulletPhysics/BulletMultiThreaded/{PosixThreadSupport,SequentialThreadSupport,btThreadSupportInterface}.cpp
    find "$SRC"/Rendering/g3d/png "$SRC"/Rendering/g3d/ijg -maxdepth 1 -name '*.c' ! -name 'pngtest.c' ! -name 'example.c' ! -name 'jmemansi.c' ! -name 'jmemname.c' ! -name 'jmemdos.c' ! -name 'jmemmac.c' ! -name 'jidctred.c' ! -name 'jdphuff.c' ! -name 'jcphuff.c'
    grep -ho 'freetype\\src\\[a-z0-9\\]*[a-z0-9]\.c' "$SRC"/Rendering/GfxRender/*.vcxproj | sort -u | tr '\\' '/' | sed "s|^|$SRC/Rendering/GfxRender/|"
    find "$SRC"/ThirdParty/opus/src "$SRC"/ThirdParty/opus/celt "$SRC"/ThirdParty/opus/silk -maxdepth 1 -name '*.c' ! -name '*demo*' ! -name 'opus_compare.c' ! -name 'repacketizer_demo.c' ! -name 'mlp_train.c'
    find "$SRC"/ThirdParty/opus/silk/float -name '*.c'
} | grep -viE '/(D3D9|D3D11|Gxm|VrApi|Win32|Windows|Xbox|durango|iOS|Mac|UnitTest)[^/]*/|Win32\.cpp$|GearVRGL|D3D|ShaderCompiler' \
  | grep -vE '/(Darwin|UWP|WinRT|Win|Samples|LibOVR|win)/|/cat/src/|_Windows|_OSX|glew|/\._|/(CrashReporter|NetPmc|ProgramMemoryChecker|HardwareInfo)\.cpp$|/script/LuaVM(Dummy|Server)\.cpp$|/Base/rbx/Crypt\.cpp$' > sources.txt
find "$PWD"/boost_1_56_0/libs/filesystem/src "$PWD"/boost_1_56_0/libs/system/src -name '*.cpp' >> sources.txt
ls "$PWD"/boost_1_56_0/libs/thread/src/{pthread/thread,pthread/once,future}.cpp "$PWD"/boost_1_56_0/libs/iostreams/src/{zlib,gzip,file_descriptor,mapped_file}.cpp >> sources.txt
sort sources.txt | xargs -P "$(nproc)" -I{} bash -c 'one "$@"' _ {} > results.txt

bash fmodstub.sh "$SRC/fmod/Android/arm64-v8a/libfmod.so"
"$CXX" -shared -Wl,-z,max-page-size=16384 -o libbetter16.so obj/*.o -static-libstdc++ -lGLESv2 -lGLESv3 -lEGL -llog -landroid \
    -Wl,--no-undefined -Wl,--no-dependent-libraries \
    -Wl,--start-group deps/lib/libcurl.a deps/lib/libssl.a deps/lib/libcrypto.a deps/lib/libvpx.a -Wl,--end-group deps/lib/libfmod.so -lz -Wl,--error-limit=0 -Wl,--demangle > link.log 2>&1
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
