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

mkdir -p $build
cd $build

cmake .. \
	-DCMAKE_TOOLCHAIN_FILE="$ANDROID_HOME/ndk/$v_ndk/build/cmake/android.toolchain.cmake" \
	-DANDROID_ABI="$abi" \
	-DANDROID_PLATFORM=android-21 \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_INSTALL_PREFIX="$prefix_dir" \
	-DBUILD_SHARED_LIBS=OFF \
	-DCOMPILE_10BIT=ON \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5

cmake --build . -j$cores
cmake --install .
