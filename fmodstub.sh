#!/bin/bash
set -e
TOOLS="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin"
"$TOOLS/llvm-nm" -D --defined-only "$1" | awk '$2 ~ /^[TW]$/ && $3 !~ /^_(init|fini|start|end|edata)/ && $3 !~ /^__/ { print ".globl " $3 "\n.type " $3 ",%function\n" $3 ":\n ret" }' > fmodstub.s
"$TOOLS/aarch64-linux-android24-clang" -shared -nostdlib fmodstub.s -Wl,-soname,libfmod.so -o deps/lib/libfmod.so
