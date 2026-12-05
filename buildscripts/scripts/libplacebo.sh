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

# 将 NDK 静态 C++ 运行时紧跟在 -lplacebo 之后，解决纯 C 链接 libmpv.so 时缺失 __gxx_personality_v0 / std::__ndk1::__itoa 符号，同时不引入 libc++_shared.so 外部依赖
sed -i 's|-lplacebo|-lplacebo -lc++_static -lc++abi|g' "$prefix_dir/lib/pkgconfig/libplacebo.pc"
