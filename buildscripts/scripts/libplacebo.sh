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

# 安装 Khronos Vulkan-Headers (>= 1.4.309) 头文件并生成 header-only 的 vulkan.pc（Libs 为空，严禁强链接 libvulkan.so），
# 配合 -Dvk-proc-addr=disabled 与 mpv 运行时 dlopen("libvulkan.so") 动态加载，
# 实现 Android 7.1~15 全版本零链接冲突 + Android 10+ 真 HDR10 Vulkan 渲染。
mkdir -p "$prefix_dir"/include "$prefix_dir"/lib/pkgconfig
cp -r ../vulkan-headers/include/vulkan "$prefix_dir"/include/
cp -r ../vulkan-headers/include/vk_video "$prefix_dir"/include/
cat >"$prefix_dir"/lib/pkgconfig/vulkan.pc <<END
Name: Vulkan
Description: Khronos Vulkan headers (dynamic dlopen loader)
Version: ${v_vulkan_headers}
Cflags: -I${prefix_dir}/include
Libs:
END

meson setup $build --cross-file "$prefix_dir"/crossfile.txt \
	--prefer-static \
	--default-library static \
	--prefix=$prefix_dir \
	-Dvulkan=enabled \
	-Dvk-proc-addr=disabled \
	-Dopengl=enabled \
	-Ddovi=enabled \
	-Dshaderc=enabled \
	-Dglslang=disabled \
	-Ddemos=false \
	-Dtests=false

ninja -C $build -j$cores
ninja -C $build install

# 将 NDK 静态 C++ 运行时紧跟在 -lplacebo 之后，解决纯 C 链接 libmpv.so 时缺失 __gxx_personality_v0 / std::__ndk1::__itoa 符号，同时不引入 libc++_shared.so 外部依赖
sed -i 's|-lplacebo|-lplacebo -lc++_static -lc++abi|g' "$prefix_dir/lib/pkgconfig/libplacebo.pc"
