#!/bin/bash
# --------------------------------------------------
set -euxo pipefail

TARGET_ARCH="${1:-}"
TARGET_ABI="${2:-}"

if [ -d "deps" ]; then
  sudo rm -r deps
fi
if [ -d "prefix" ]; then
  sudo rm -r prefix
fi

./download.sh
./patch.sh

# --------------------------------------------------

if [ -f "scripts/ffmpeg" ]; then
  rm scripts/ffmpeg.sh
fi
cp flavors/full.sh scripts/ffmpeg.sh

# --------------------------------------------------

if [ -n "$TARGET_ARCH" ]; then
  ./build.sh --arch "$TARGET_ARCH"
  ABIS=("$TARGET_ABI")
else
  ./build.sh
  ABIS=(arm64-v8a armeabi-v7a x86 x86_64)
fi

if [ -n "$TARGET_ABI" ]; then
  zip -r "debug-symbols-full-${TARGET_ABI}.zip" "prefix/${TARGET_ABI}/lib"
else
  zip -r debug-symbols-full.zip prefix/*/lib
fi

. ./include/depinfo.sh
LLVM_BIN="./sdk/android-sdk-linux/ndk/$v_ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
LLVM_NM="$LLVM_BIN/llvm-nm"
LLVM_READELF="$LLVM_BIN/llvm-readelf"
LLVM_STRIP="$LLVM_BIN/llvm-strip"

for abi in "${ABIS[@]}"; do
  SO="prefix/$abi/usr/local/lib/libmpv.so"
  if "$LLVM_NM" -D -u "$SO" | grep -E " U (vk[A-Z]|__gxx_|__cxa_begin_catch|_ZSt|_ZNSt)"; then
    echo "ERROR: libmpv.so ($abi) still has unresolved Vulkan or C++ ABI symbols!"
    exit 1
  fi
  if "$LLVM_READELF" -d "$SO" | grep -E "NEEDED.*(libvulkan\.so|libc\+\+_shared\.so)"; then
    echo "ERROR: libmpv.so ($abi) unexpectedly depends on libvulkan.so or libc++_shared.so!"
    exit 1
  fi
  "$LLVM_STRIP" --strip-all "$SO"
done

# --------------------------------------------------

cd deps/media-kit-android-helper

sudo chmod +x gradlew
./gradlew assembleRelease

unzip -o app/build/outputs/apk/release/app-release.apk -d app/build/outputs/apk/release

for abi in "${ABIS[@]}"; do
  cp "../../prefix/$abi/usr/local/lib/libmpv.so" "app/build/outputs/apk/release/lib/$abi"
done

cd app/build/outputs/apk/release

for abi in "${ABIS[@]}"; do
  zip -r "full-$abi.jar" "lib/$abi"/*.so
done

md5sum full-*.jar

cd ../../../../../../..

mkdir -p artifacts/full
cp deps/media-kit-android-helper/app/build/outputs/apk/release/full-*.jar artifacts/full/
if [ -n "$TARGET_ABI" ] && [ -f "debug-symbols-full-${TARGET_ABI}.zip" ]; then
  mv "debug-symbols-full-${TARGET_ABI}.zip" artifacts/full/
fi
