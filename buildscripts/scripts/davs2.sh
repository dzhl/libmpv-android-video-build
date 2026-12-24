#!/bin/bash -e

. ../../include/depinfo.sh
. ../../include/path.sh

if [ "$1" == "build" ]; then
	true
elif [ "$1" == "clean" ]; then
	rm -rf build/linux/_build$ndk_suffix
	exit 0
else
	exit 255
fi

# davs2's configure builds in-source under build/linux; clean previous arch artifacts
cd build/linux
make distclean >/dev/null 2>&1 || true

# Use --disable-asm for reliable cross-compilation across all Android ABIs with NDK Clang
# and avoid text relocations on x86/armeabi-v7a.
CONF=1 \
CC="$CC" \
CXX="$CXX" \
AR="$AR" \
RANLIB="$RANLIB" \
STRIP=llvm-strip \
./configure \
	--host="$ndk_triple" \
	--prefix="$prefix_dir" \
	--disable-cli \
	--bit-depth=10 \
	--disable-asm \
	--extra-cflags="-fPIC"

make -j$cores
make install

# Ensure static pkg-config does not pull in libc++_shared
if [ -f "$prefix_dir/lib/pkgconfig/davs2.pc" ]; then
	sed -i 's/-lstdc++//g; s/-lc++_shared//g' "$prefix_dir/lib/pkgconfig/davs2.pc"
fi
