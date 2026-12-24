#!/bin/bash -e

. ../../include/depinfo.sh
. ../../include/path.sh

build=_build$ndk_suffix

if [ "$1" == "build" ]; then
	true
elif [ "$1" == "clean" ]; then
	rm -rf $build
	exit 0
else
	exit 255
fi

case "$ndk_triple" in
	aarch64-*) abi=arm64-v8a ;;
	arm-*)     abi=armeabi-v7a ;;
	x86_64-*)  abi=x86_64 ;;
	i686-*)    abi=x86 ;;
	*)         echo "Unsupported ndk_triple: $ndk_triple" >&2; exit 1 ;;
esac

# 1. Android Bionic bundles pthread inside libc (no separate libpthread.a).
# 2. Android armeabi-v7a uses softfp ABI, NOT hard-float (-mfloat-abi=hard breaks FindThreads/linking).
sed -i '/find_package(Threads/d' source/CMakeLists.txt
sed -i 's/-mfloat-abi=hard/-mfloat-abi=softfp/g' source/CMakeLists.txt
sed -i 's/\bpthread\b//g; s/-lpthread//g' CMakeLists.txt source/CMakeLists.txt 2>/dev/null || true

mkdir -p $build
cd $build

env -u LDFLAGS -u CC -u CXX -u AR -u RANLIB -u AS \
cmake .. \
	-DCMAKE_TOOLCHAIN_FILE="$ANDROID_HOME/ndk/$v_ndk/build/cmake/android.toolchain.cmake" \
	-DANDROID_ABI="$abi" \
	-DANDROID_PLATFORM=android-21 \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_INSTALL_PREFIX="$prefix_dir" \
	-DBUILD_SHARED_LIBS=OFF \
	-DCOMPILE_10BIT=ON

cmake --build . --target uavs3d -j$cores
cmake --install . --component Unspecified 2>/dev/null || {
	mkdir -p "$prefix_dir/lib/pkgconfig" "$prefix_dir/include"
	cp -f source/libuavs3d.a "$prefix_dir/lib/"
	cp -f ../source/decoder/uavs3d.h "$prefix_dir/include/"
}

# Normalize pkg-config with sysroot-relative prefix and clean libs (no -lpthread)
cat >"$prefix_dir/lib/pkgconfig/uavs3d.pc" <<EOF
prefix=/
exec_prefix=\${prefix}
includedir=\${prefix}/include
libdir=\${exec_prefix}/lib

Name: uavs3d
Description: AVS3 decoder library
Version: 1.2.1
Libs: -L\${libdir} -luavs3d -lm
Cflags: -I\${includedir}
EOF
