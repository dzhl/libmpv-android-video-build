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

unset CC CXX

# 禁用 Vulkan（规避 Android 7.x 缺 vkGetPhysicalDeviceProperties2 与未链接 libvulkan.so 导致 dlopen 失败），
# 专注启用 OpenGL ES 后端 + Dolby Vision 重塑着色器，实现 Android 7.1~15 全版本零链接冲突 + vo=gpu-next 杜比支持。
meson setup $build --cross-file "$prefix_dir"/crossfile.txt \
	--prefer-static \
	--default-library static \
	--prefix=$prefix_dir \
	-Dvulkan=disabled \
	-Dvk-proc-addr=disabled \
	-Dopengl=enabled \
	-Ddovi=enabled \
	-Dshaderc=disabled \
	-Dglslang=disabled \
	-Ddemos=false \
	-Dtests=false

ninja -C $build -j$cores
ninja -C $build install
