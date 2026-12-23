# frana turnip 830

A Turnip (Mesa Vulkan) driver built for the **Eden** Switch emulator on the **Samsung Galaxy S25** (Snapdragon 8 Elite for Galaxy, **Adreno 830**). It loads in Eden as a custom GPU driver, with no root needed.

## Download

Get **frana-turnip-830-20261223-r12.zip** from the latest stable release, [frana turnip 830 (20261223-r12)](https://github.com/frana032/turnip-830-eden/releases/tag/frana-turnip-830-20261223-r12). It is built from the `stabile` branch.

Older builds are kept for comparison: `frana-turnip-830-20261222-r11` (the previous stable), `frana-turnip-830-20261216-r10`, `frana-turnip-830-20261214-r9`, `prova-r8-20261213-r8` (the first frana turnip 830), `driver-20261212-r6` and the `prova-20261212-r7` test build.

## Install in Eden

1. Download the `frana-turnip-830` zip to the phone. Don't extract it.
2. In Eden, open **Settings > GPU driver manager**, tap **Install**, and pick the zip.
3. Select **frana turnip 830** as the active driver, then restart the game.

To go back, select the system driver in the same screen.

## What's inside

The base is upstream Mesa `main` at `a169d5794bb5` (2026-12-10, 27.0.0-devel), which already supports the Adreno 830. The patches below are applied on top of it. The changes of my own only take effect on Adreno 8xx GPUs.

| # | Patch | Source |
|---|-------|--------|
| 1 | Also recognise the Adreno 830 KGSL rev-0 chip id that some firmware reports | own |
| 2 | Cap the NIR optimisation loop at 4 rounds on A8XX. It compiles shaders about 5% faster, with identical output on 50 Eden shaders | own, idea from Lemon-Ade |
| 3 | Larger pipeline and KGSL profiling suballocators, so there are fewer allocations while shaders are created | Lemon-Ade |
| 4 | Read the Qualcomm UBWC flag in the fallback gralloc path, which fixes garbled output with some Samsung gralloc versions | idea from whitebelyash, with an added safety check |
| 5 | Back off instead of busy-spinning a CPU core while waiting for query results, which Eden does every frame | own (battery) |
| 7 | A8XX workaround QCTDD11454083 for indexed draws with degenerate triangles | Mesa `e9532f4a05` (Danylo Piliaiev) |
| 8 | Compute shaders that ask for more than 32 KB of shared memory no longer crash Eden or corrupt a GPU register | own |
| 9 | Don't dereference `fs->compiler` in `emit_fs_inputs()`, which fixes a crash with the empty fragment shader | Mesa `b6d490eaa1` (Birk Skyum) |
| 10 | `nir/range_analysis`: fix the upper bound of `ishr` with possibly negative sources, which could miscompile unsigned comparisons | Mesa `15f28d15d5` |
| 11 | NIR: don't poison float-to-int conversions just below the minimum | Mesa `8867770e29` (Lukas Lipp) |
| 12 | `nir_opt_large_constants`: check the offset for every component | Mesa `d361fa5fb1` (Georg Lehmann) |
| 13 | NIR: add a `find_lsb` lowering with `ufind_msb_rev` and `bitfield_reverse` | Mesa `b2b2bfc013` (Emma Anholt) |
| 14 | ir3: use the NIR `find_lsb` lowering, which fixes 16-bit `find_lsb` | Mesa `ed2c40e6e7` (Emma Anholt) |
| 15 | ir3: add the missing `icsel_eqz` case to `lower_bit_size` | Mesa `d1ceff6dcc` (Emma Anholt) |
| 16 | NIR divergence analysis: handle depth and stencil input attachment loads instead of hitting its assert | Mesa `95e9223` (Christian Gmeiner) |
| 17 | Vulkan runtime: check the hash table creation in `vk_meta_device_init`, so a failed allocation can't crash later | Mesa `f84b957` (Zeng Cheng) |
| 18 | Vulkan runtime: initialise `swapchain_name_mtx` (used when a swapchain gets a debug name) and free the names on device destroy | Mesa `38c54aa` (Zeng Cheng) |
| 19 | Vulkan runtime: initialise the device mutexes only after the step that can fail, so they aren't leaked | Mesa `7b1b1c6` (Zeng Cheng) |
| 20 | Turnip LRZ: stop writing the low-resolution depth buffer when the fragment shader reads input attachments, so earlier draws are no longer culled by mistake | Mesa `cc35860` (Danylo Piliaiev) |
| 21 | `nir_opt_shrink_vectors`: keep phi components that an `if` condition reads, which fixes a miscompiled comparison | Mesa `6084c28` (Pavel Ondračka) |
| 22 | NIR constant folding: fix a typo in the check that turns `txd` with zero derivatives into `txl` | Mesa `1606664` (Karmjit Mahil) |
| 23 | Vulkan runtime: replace the rasterization order access state on each pipeline bind instead of OR-ing it, so it doesn't stay on by mistake | Mesa `6a26bd5` (Iago Toral Quiroga) |
| 24 | SPIR-V to NIR: keep a selection's wrapper loop when any exit needs it, so a break that skips an early merge block is no longer lost and the skipped code doesn't run | Mesa `c53e5fe` (Daniel Schürmann) |
| 25 | SPIR-V to NIR: propagate a `continue` through nested wrapper loops (switch inside switch), so code after the inner switch no longer runs before the continue | Mesa `9232a22` (Daniel Schürmann) |
| 26 | Turnip: keep the VS constant invalidation when an indirect draw uploads the driver-params UBO, which fixes a wrong `gl_DrawID` in multi-draw indirect on A750+ and A8XX (Adreno 830 included) | Mesa `7f2a03c` (sergeymetallic) |

Patch 6 is not in this release. It made Eden prefer GMEM rendering, as a battery-saving variant, and is still in `patches/variante-gmem`.

The patch files are in `patches/` (1–5), `patches/prova/` (7–8), `patches/r8/` (9–15) `patches/r9/` (16–19), `patches/r10/` (20–23), `patches/r11/` (24–25) and `patches/r12/` (26) on the `stabile` branch.

## Compatibility and limits

- **Device:** built and tuned for the Adreno 830 (Galaxy S25 family) on Android with KGSL. It may run on other Adreno 8xx GPUs but has not been tested there. It is not meant for Adreno 6xx or 7xx.
- **App:** made for Eden. Other emulators that load adrenotools drivers may work, but they are untested.
- **Testing:** the build was checked on GitHub Actions. That check covers an ARM64 library, the `HMI` entry point, no extra library dependencies and a valid `meta.json`. Compiling Eden's shaders was also checked on a simulated Adreno 830. It has **not** been benchmarked on a phone, so performance, battery use and rendering can vary by game.
- **Expectations:** the newer fixes target rendering bugs and crashes. They don't add FPS.
- **Not included:** A7XX instruction timings on A8XX, forced concurrent binning, and `-ffp-contract=fast`. These are left out on purpose because they risk wrong results or slowdowns. See `LEGGIMI.md` (Italian) for the reasoning.

## Building it yourself

You need Linux x86_64 and Android NDK r27 or newer:

```
export ANDROID_NDK_HOME=/path/to/android-ndk-r27c
./build-android.sh
```

Alternatively, run **Actions > Build Turnip 830 Eden > Run workflow** on the branch you want. Every workflow runs only when started by hand; pushing commits does not start a build.

## Credits

- **Mesa / Turnip** developers, including Danylo Piliaiev, Emma Anholt, Georg Lehmann, Birk Skyum, Lukas Lipp, Christian Gmeiner, Zeng Cheng, Pavel Ondračka, Karmjit Mahil and Iago Toral Quiroga for the upstream fixes included here.
- **Lemon-Ade** for the suballocator and shader compile-time ideas.
- **whitebelyash** (gen8 branch) for the UBWC gralloc idea.
- **MrPurple** (purple-turnip) for the reference package layout.

## License

Mesa, and Turnip with it, is released under the **MIT license**, and the patches in this repository are under the same terms. See [Mesa's license page](https://docs.mesa3d.org/license.html) for the full text and the licenses of individual Mesa components.
