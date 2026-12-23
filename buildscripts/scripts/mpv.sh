#!/bin/bash -e

. ../../include/depinfo.sh
. ../../include/path.sh

build=_build$ndk_suffix

if [ "$1" == "build" ]; then
	true
elif [ "$1" == "clean" ]; then
	rm -rf _build$ndk_suffix
	exit 0
else
	exit 255
fi

unset CC CXX # meson wants these unset

# Meson famously forbids pkg-config for iconv, so we MUST use standard C compiler environment variables 
# to tell the compiler where our sysroot dependencies (like libiconv.a) are located.
# CPATH and LIBRARY_PATH are processed natively by clang without emitting unused argument warnings.
export CPATH="$prefix_dir/include"
export LIBRARY_PATH="$prefix_dir/lib"

meson setup $build --cross-file "$prefix_dir"/crossfile.txt \
	-Dc_args="-I$prefix_dir/include" \
	-Dc_link_args="-L$prefix_dir/lib -Wl,--no-undefined" \
	--prefer-static \
	--default-library shared \
	-Dgpl=false \
	-Dlibmpv=true \
 	-Dlua=disabled \
 	-Dcplayer=false \
 	-Diconv=enabled \
	-Dvulkan=enabled \
	-Dlibcurl=disabled \
 	-Dmanpage-build=disabled

ninja -C $build -j$cores
DESTDIR="$prefix_dir" ninja -C $build install

# 硬性安全门禁：严禁 libmpv.so 在 DT_NEEDED 中强链接 libvulkan.so 或 libc++_shared.so，确保 Android 7.1 (N1) 零加载崩溃
needed_libs=$(llvm-readelf -d "$prefix_dir/lib/libmpv.so" | grep NEEDED || true)
echo "libmpv.so DT_NEEDED:"
echo "$needed_libs"
if echo "$needed_libs" | grep -qE "libvulkan\.so|libc\+\+_shared\.so"; then
	echo "ERROR: libmpv.so must NOT link libvulkan.so or libc++_shared.so!" >&2
	exit 1
fi

ln -sf "$prefix_dir"/lib/libmpv.so "$native_dir"
