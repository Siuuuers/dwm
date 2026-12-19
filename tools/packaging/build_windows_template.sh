#!/usr/bin/env bash
# Cross-compile the optional x86-64 release template on a Linux x86-64 Cloud runner.
set -euo pipefail

output=$(realpath -m "${1:?Supply a new output .exe path}")
if [[ -e "$output" ]]; then echo "Output exists: $output" >&2; exit 1; fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"

fetch() {
    curl --fail --location --silent --show-error --retry 3 "$1" -o "$2"
    echo "$3  $2" | sha256sum --check
}

fetch https://github.com/godotengine/godot/releases/download/4.6.3-stable/godot-4.6.3-stable.tar.xz \
    godot.tar.xz 2261028c0dfc10e0cf4800a5b2e5a57ea241f72965162327f5764d536a69a46a
fetch https://github.com/mstorsjo/llvm-mingw/releases/download/20261202/llvm-mingw-20261202-ucrt-ubuntu-22.04-x86_64.tar.xz \
    llvm.tar.xz a6e2251b0e80035795726afe6b8f5be7c095826ff28434188ce18c4b82f0802b
fetch https://github.com/godotengine/godot-nir-static/releases/download/25.3.1-1/godot-nir-static-x86_64-llvm-release.zip \
    mesa.zip 2dafbb19d984c67a648a2f6b1e09d9b59512190ccc3c505518772b53dce61612
fetch https://github.com/godotengine/godot-accesskit-c-static/releases/download/0.21.2/accesskit-c-0.21.2.zip \
    accesskit.zip 02a08691b78fc6f8f88f6546e997b9f90b4ecbedf5ca5c621dbab144a4b18964

mkdir llvm
tar xf godot.tar.xz
tar xf llvm.tar.xz --strip-components=1 -C llvm
unzip -q mesa.zip -d mesa
unzip -q accesskit.zip '*/lib/windows/x86_64/mingw-llvm/static/*' '*/include/*'
python3.12 -m pip install --target="$work/lib" --only-binary=:all: --require-hashes -r /dev/stdin <<'PACKAGES'
scons==4.9.1 --hash=sha256:d2db1a22eb6039e97cbbb0106f18f435af033d0aad190299c9688378e2810a5e
mako==1.3.12 --hash=sha256:8f61569480282dbf557145ce441e4ba888be453c30989f879f0d652e39f53ea9
markupsafe==3.0.3 --hash=sha256:d6dd0be5b5b189d31db7cda48b91d7e0a9795f31430b7f271219ab30f1d3ac9d
packaging==25.0 --hash=sha256:29572ef2b1f17581046b3a2227d5c611fb25ec70ca1ba8554b24b0e69331a484
PACKAGES

export PATH="$work/llvm/bin:$work/lib/bin:$PATH" PYTHONPATH="$work/lib"
cd godot-4.6.3-stable
# This offline player uses Windows roots for TLS. Keep mbedTLS for desktop identity.
scons -j4 platform=windows arch=x86_64 target=template_release use_mingw=yes use_llvm=yes \
    optimize=size_extra lto=thin scu_build=yes scu_limit=16 \
    "ccflags=-ffile-compilation-dir=. -ffile-prefix-map=$work=." \
    linkflags=-Wl,--no-insert-timestamp,--gc-sections,--icf=safe,--threads=4 \
    disable_3d=yes disable_navigation_2d=yes disable_physics_2d=yes minizip=no builtin_certs=no \
    modules_enabled_by_default=no \
    module_{freetype,gdscript,glslang,jpg,mbedtls,regex,svg,text_server_adv,webp}_enabled=yes \
    d3d12=yes mesa_libs="$work/mesa" accesskit_sdk_path="$work/accesskit-c-0.21.2"
llvm-strip -s -o "$output" bin/godot.windows.template_release.x86_64.llvm.exe
sha256sum "$output"
