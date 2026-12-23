#!/usr/bin/env bash
# Builds two Turnip driver zips for Eden on the Galaxy S25 (Adreno 830),
# loadable as custom drivers (adrenotools) without root:
#   frana-turnip-830-<ver>.zip   stable build "frana turnip 830" (normal rendering)
#
# Needs: Linux x86_64, git, python3 (with mako, pyyaml, packaging), meson >= 1.4,
# ninja, flex, bison, zip, glslang (glslangValidator), patchelf, and the Android NDK (r27 or newer).
#   export ANDROID_NDK_HOME=/path/to/android-ndk-r27c
#   ./build-android.sh
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
: "${ANDROID_NDK_HOME:?Set ANDROID_NDK_HOME to the Android NDK folder}"
MESA_REPO=${MESA_REPO:-https://gitlab.freedesktop.org/mesa/mesa.git}
MESA_COMMIT=a169d5794bb5bbe7374a5909742c9efb2be05ace   # main, 2026-12-10, Mesa 27.0.0-devel
SDK=34                                                  # S25 runs Android 16 (API 36)
WORK=${WORK:-$HERE/work}
VER=${VER:-$(date +%Y%m%d)}

TC="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
[ -x "$TC/aarch64-linux-android$SDK-clang" ] || { echo "NDK clang not found in $TC"; exit 1; }

mkdir -p "$WORK"
if [ ! -d "$WORK/mesa/.git" ]; then
  git init -q "$WORK/mesa"
  git -C "$WORK/mesa" remote add origin "$MESA_REPO"
fi
git -C "$WORK/mesa" fetch -q --depth 1 origin "$MESA_COMMIT"

# Generic CPU flags: ARMv8.2 with fp16 and dot product is a safe subset of the
# Oryon cores. No -ffast-math / -ffp-contract=fast: they change how the shader
# compiler folds constants on the CPU and can alter what games render.
cat > "$WORK/cross-android.txt" <<EOF
[binaries]
ar = '$TC/llvm-ar'
c = ['$TC/aarch64-linux-android$SDK-clang']
cpp = ['$TC/aarch64-linux-android$SDK-clang++']
c_ld = 'lld'
cpp_ld = 'lld'
strip = '$TC/llvm-strip'
pkg-config = ['/usr/bin/env', 'false']

[built-in options]
c_args = ['-march=armv8.2-a+fp16+dotprod']
cpp_args = ['-march=armv8.2-a+fp16+dotprod', '-fno-exceptions', '-fno-unwind-tables', '-fno-asynchronous-unwind-tables']
# Link libc++ statically so the driver doesn't need libc++_shared.so on the phone.
# It must be a link argument: as a compiler argument it breaks Meson's flag checks.
cpp_link_args = ['-static-libstdc++']

[host_machine]
system = 'android'
cpu_family = 'aarch64'
cpu = 'armv8'
endian = 'little'
EOF

build_variant() {
  local name=$1 label=$2; shift 2
  local src="$WORK/src-$name" bld="$WORK/build-$name"
  rm -rf "${src:?}" "${bld:?}"
  git -C "$WORK/mesa" worktree prune
  git -C "$WORK/mesa" worktree add -q --detach "$src" "$MESA_COMMIT"
  git -C "$src" -c user.name=build -c user.email=build@localhost am -q "$@"

  meson setup "$bld" "$src" --cross-file "$WORK/cross-android.txt" \
    -Dbuildtype=release -Db_ndebug=true -Db_lto=false -Dstrip=true \
    -Dplatforms=android -Dplatform-sdk-version=$SDK -Dandroid-stub=true \
    -Dandroid-strict=false -Dandroid-libbacktrace=disabled \
    -Dgallium-drivers= -Dvulkan-drivers=freedreno -Dfreedreno-kmds=kgsl \
    -Dtools= -Dglx=disabled -Degl=disabled -Dgbm=disabled -Dopengl=false \
    -Dgles1=disabled -Dgles2=disabled -Dllvm=disabled -Dvalgrind=disabled \
    -Dlibunwind=disabled -Dlmsensors=disabled -Dvideo-codecs= \
    -Dzstd=disabled -Dspirv-tools=disabled -Dzlib=enabled -Dexpat=disabled \
    -Dbuild-tests=false
  ninja -C "$bld" src/freedreno/vulkan/libvulkan_freedreno.so

  local out="$WORK/zip-$name" zipname="turnip-830-$name-$VER.zip"
  local lib="vulkan.$(echo "$name" | tr -d '-').so"
  rm -rf "${out:?}"; mkdir -p "$out"
  # Same package layout as other Turnip driver zips (e.g. MrPurple T31v2):
  # meta.json + vulkan.<name>.so at the top level, library soname vulkan.adreno.so.
  cp "$bld/src/freedreno/vulkan/libvulkan_freedreno.so" "$out/$lib"
  patchelf --set-soname vulkan.adreno.so "$out/$lib"
  cat > "$out/meta.json" <<EOF
{
  "schemaVersion": 1,
  "name": "${DISPLAY_NAME:-Turnip 830 Eden ${label}($VER)}",
  "description": "Mesa 27.0.0-devel $(echo $MESA_COMMIT | cut -c1-7) with Adreno 830 patches for Eden",
  "author": "Francesco",
  "packageVersion": "$VER",
  "vendor": "Mesa",
  "driverVersion": "27.0.0-devel-$VER",
  "minApi": 30,
  "libraryName": "$lib"
}
EOF
  rm -f "${HERE:?}/${zipname:?}"
  (cd "$out" && zip -q -X "$HERE/$zipname" meta.json "$lib")
  echo "Built $HERE/$zipname"
}

# Stable build "frana turnip 830" (branch "stabile"): r8 plus patches/r9
# (4 upstream Mesa fixes, 2026-12-14) plus patches/r10 (4 upstream Mesa
# fixes, 2026-12-14/15) plus patches/r11 (2 upstream SPIR-V control-flow
# fixes, 2026-12-21) plus patches/r12 (1 upstream Turnip fix for gl_DrawID
# in multi-draw indirect on A750+/A8XX, 2026-12-22). Normal variant only.
DISPLAY_NAME="frana turnip 830" build_variant frana "" "$HERE"/patches/0*.patch "$HERE"/patches/prova/0*.patch "$HERE"/patches/r8/0*.patch "$HERE"/patches/r9/0*.patch "$HERE"/patches/r10/0*.patch "$HERE"/patches/r11/0*.patch "$HERE"/patches/r12/0*.patch
mv "$HERE/turnip-830-frana-$VER.zip" "$HERE/frana-turnip-830-$VER.zip"
echo "Renamed to $HERE/frana-turnip-830-$VER.zip"
