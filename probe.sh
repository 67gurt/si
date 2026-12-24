#!/bin/bash
src="$1"
cxx="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang++"
ok=0
bad=0
: > probe.log
mkdir -p shim
python3 -I casefix.py "$src"
mapfile -t incs < includes.txt
for f in "$src"/Base/*.cpp "$src"/Rendering/GfxCore/GL/*.cpp jni/*.cpp; do
    [ -f "$f" ] || continue
    case "$f" in *ContextGLWin32.cpp|*GearVRGL.cpp) continue ;; esac
    if "$cxx" -fsyntax-only -std=gnu++98 -fexceptions -frtti -fno-caret-diagnostics -ferror-limit=5 \
        -I"$src/Base/include" -DROBLOX_BOOST_CONFIGS -DBOOST_NO_CXX11_HDR_TUPLE -DBOOST_NO_CXX11_ALLOCATOR -Icompat -Ishim "${incs[@]}" -I"$src/Rendering/VrApi/Include" -I"$src/App/include" -I"$src/Log/include" -I"$src/Rendering/RbxG3D/include" -I"$PWD/sdl/include" -isystem "$PWD/boost_1_56_0" \
        -I"$src/Rendering/GfxCore/include" -I"$src/Rendering/g3d/include" \
        -I"$src/Rendering/GfxCore" "$f" >> probe.log 2>&1; then
        ok=$((ok + 1))
    else
        bad=$((bad + 1))
        echo "FAILED $f" >> probe.log
    fi
done
echo "compiled: $ok  failed: $bad" | tee summary.txt
grep -ho "error: .*" probe.log | sort | uniq -c | sort -rn | head -40 >> summary.txt
