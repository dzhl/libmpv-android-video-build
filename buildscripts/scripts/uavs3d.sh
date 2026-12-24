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

# Android Bionic bundles pthread inside libc; strip standalone -lpthread from CMake & pkg-config
sed -i 's/\bpthread\b//g; s/-lpthread//g' CMakeLists.txt source/CMakeLists.txt uavs3d.pc.in 2>/dev/null || true

mkdir -p $build
cd $build

# Let NDK CMake toolchain manage linker flags cleanly and inform FindThreads that Bionic provides pthreads in libc
env -u LDFLAGS -u CC -u CXX -u AR -u RANLIB -u AS \
cmake .. \
	-DCMAKE_TOOLCHAIN_FILE="$ANDROID_HOME/ndk/$v_ndk/build/cmake/android.toolchain.cmake" \
	-DANDROID_ABI="$abi" \
	-DANDROID_PLATFORM=android-21 \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_INSTALL_PREFIX="$prefix_dir" \
	-DBUILD_SHARED_LIBS=OFF \
	-DCOMPILE_10BIT=ON \
	-DCMAKE_THREAD_LIBS_INIT="" \
	-DCMAKE_HAVE_THREADS_LIBRARY=1 \
	-DCMAKE_USE_PTHREADS_INIT=1 \
	-DTHREADS_PREFER_PTHREAD_FLAG=OFF

cmake --build . --target uavs3d -j$cores
cmake --install . --component Unspecified 2>/dev/null || {
	mkdir -p "$prefix_dir/lib/pkgconfig" "$prefix_dir/include"
	cp -f source/libuavs3d.a "$prefix_dir/lib/"
	cp -f ../source/decoder/uavs3d.h "$prefix_dir/include/"
	if [ -f uavs3d.pc ]; then
		cp -f uavs3d.pc "$prefix_dir/lib/pkgconfig/"
	fi
}

if [ -f "$prefix_dir/lib/pkgconfig/uavs3d.pc" ]; then
	sed -i 's/-lpthread//g' "$prefix_dir/lib/pkgconfig/uavs3d.pc"
fi
