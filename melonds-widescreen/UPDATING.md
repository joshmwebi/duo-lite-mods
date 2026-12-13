# Keeping the patch through GammaOS updates

## How it is installed on the device

- The patched build is at `/data/adb/melonds-nano/melonds-nano-armv80`.
- A boot hook, [`device/melonds-nano-patch.rc`](device/melonds-nano-patch.rc), sits at `/odm/etc/init/` on the device. After every boot it bind-mounts that build over GammaOS's `/system/bin/melonds-nano-armv80`.
- Rebuilds only replace the file in `/data/adb` (`deploy.ps1`). The hook never has to be touched again.

## What a GammaOS update does

The installer reflashes `/odm`, which removes the hook, so the device runs GammaOS's own melonds-nano. This is deliberate: an old patched build never runs on a newer GammaOS. Nothing breaks; the game just goes back to stock 4:3 until it is repatched.

There are two ways to update, and only one keeps data:

- **Full flash package** (`FlashPartitions.bat`): erases the whole device. Back up the saves first.
- **Launcher OTA** (System Update in the nano home): keeps data. `/system/bin/gammaos-ota` flashes only the partitions listed in the package's `manifest.json` (unzipped to `/data/gammaos_ota/package`), backs each one up first and rolls back on failure. If that list doesn't include `odm`, the hook survives. So before an OTA, rename the build in `/data/adb/melonds-nano/` (for example to `melonds-nano-armv80.v1.5.0-widescreen`), and the hook then mounts nothing. A repatched build goes back under the plain name.

## Repatching (ask an agent: "GammaOS updated, repatch melonds-nano per UPDATING.md")

Our changes live in [`melonds-nano-widescreen.patch`](melonds-nano-widescreen.patch). It is made against the **stock GammaOS 1.5.1** melonds-nano. That base source zip is kept in the repo root's `stock-backup/GammaOS-1.5.1-sources-931d9ab4af2775ac.zip` (the 1.5.0 one is beside it). The full 1.5.1 package is extracted at `C:\GammaOS-1.5.1`. The source zip sits inside the download's encrypted inner `.7z`, which takes the archive password from the download portal; Windows' `tar` can't open it, so use `py7zr` in a throwaway venv.

### 1. Three-way merge

In a temporary git repo (`git config core.autocrlf false`):

1. Commit the stock base version's `GammaOS-<base>-sources/melonds-nano/` as the base.
2. Branch `ours`: apply the patch with `git apply`, then commit.
3. Branch `theirs` from the base: replace the tree with the new version's `melonds-nano/` from `C:\GammaOS\source\GammaOS-<new>-sources-*.zip`, then commit.
4. Merge `theirs` into `ours` and resolve any conflicts. [`PATCH-NOTES.md`](PATCH-NOTES.md) maps every change, says which ones run with widescreen off, and lists the conflicts expected with 1.5.1 (it has its own seam fix). Our edits are in:
   - `core/src/GPU*_Vulkan.*` and its shaders
   - the `frontend/` presenter, settings and menu
   - the `src/GPU3D.*` part of `patches/0003-video.patch`
5. `patches/0003-video.patch` always conflicts, because the patch edits a patch. Don't resolve it as text. Instead:
   1. Apply each side's 0003 to a copy of `upstream/melonDS/src/GPU*`.
   2. Run `git merge-file` on `src/GPU3D.cpp`/`.h`.
   3. Rebuild 0003 the way `source-tree.sh update` does: `diff -u --label a/<f> --label b/<f>` from upstream to the merged file, for each `src/GPU*` file in `LC_ALL=C sort` order. Rebuilding the stock side's 0003 this way gives a byte-identical file, which is how to check the method.

### 2. Build

1. Replace the repo root's `melonds-nano/` with the merged tree.
2. Assemble `.build/src` the way `tools/source-tree.sh stage` does: copy `upstream/melonDS`, apply `patches/*.patch` with `patch -p1`, then overlay `core/`. There is no rsync on Windows.
3. Configure `.build/build-armv80`. Settings that differ from the defaults:
   - Generator `Ninja`, `CMAKE_MAKE_PROGRAM=.toolchain/ninja.exe`, CMake from `.toolchain/cmake-3.31.6-windows-x86_64`
   - `CMAKE_TOOLCHAIN_FILE=.toolchain/android-ndk-r27c/build/cmake/android.toolchain.cmake`, `ANDROID_ABI=arm64-v8a`, `ANDROID_PLATFORM=android-30`, `CMAKE_BUILD_TYPE=Release`
   - `BUILD_MELONDS_NANO=ON`, `BUILD_QT_SDL=OFF`, `ENABLE_VKRENDERER=ON`, `ENABLE_OGLRENDERER=OFF`, `ENABLE_JIT=ON`, `USE_VCPKG=OFF`, `MELONDS_STRIP=ON`, `MELONDS_NANO_DIR=<repo>/melonds-nano`
   - C and C++ flags: `-march=armv8-a+crc+aes+sha2 -mtune=cortex-a55 -DMELONDS_NANO_ARMV80=1` (the Duo Lite has no LSE atomics)
4. Build only the `melonds-nano` target (`ninja melonds-nano`). The default target also builds `vktest`, which fails on its unset `VKTEST_GLSLC`.
5. The 1.5.1 source bundle lacks `common/src/NanoSliderHud.h`: `common.files` forgot it, and `VolumeHud.cpp` includes it. The patch adds it, copied unchanged from the same bundle's `drastic-nano/common/src/`. Drop it from the patch if a later bundle ships it.
6. Regenerate the patch against the **new** stock version (`git diff theirs <final>`), check it with `git apply --check` on a clean stock tree, and keep the new base zip in `stock-backup/`.

### 3. Deploy and test

1. Run `deploy.ps1`.
2. Test on the device:
   - Overworld: no black dashes at normal speed or during fast-forward.
   - Battle: HP boxes closed at the 4:3 edge, scene continued beside the text box.
3. Before loading any test states, copy the player's `.sav` and `_9.mst`/`.png` to the PC, and copy them back afterwards. Loading a state rewrites the `.sav` on disk, and quitting rewrites slot 9.
4. Testing tools: the hooks are props named `sys.gammaos.melonds_nano.<load_state|save_state|shot|menu>`. `sys.gammaos.melonds_nano.start 1` launches the game named in `/data/system/nano_melonds_nano_rom.txt`. The service throws away stderr, so to see the log, stop `gammaos-nano` and run `/system/bin/melonds-nano --session 2> file` by hand.
5. Don't `kill -9` a session unless it is truly hung (SIGTERM exits cleanly). Watch for a **15 fps state**: the bottom (DP) panel's vblank arrives only every 4th refresh (70.2 ms apart), so the FPS overlay reads `BLIT 15.0 / GAME 15.0` and emu load drops to about 9%. It showed up once after a hard kill and once after the device slept on its own while idle; power-button sleep/wake (10 s and 90 s) didn't trigger it. A reboot clears it. Throw away any test run made in that state. A second-opinion read of `frontend/DrmScanout.cpp` suggested detecting it (DP vblank intervals over 3 periods while DSI is fine), freezing the DP clock-trim learning, and doing one `PanelsOff()`/`Relight()` recovery; not built yet.
6. A frozen session can be inspected with `debuggerd -b <pid>`. To symbolize it, relink the binary without `-s`: take the link line from `ninja -t commands melonds-nano`. Stripping doesn't move code, so the addresses match.

### 4. Reinstall the boot hook (only if the update replaced `/odm`)

The 1.5.1 OTA flashed only `system` and `vendor`, so the hook survived and these steps weren't needed. Check the OTA's `manifest.json` partition list first.

1. Back up the device's new `odm`: `dd if=/dev/block/mapper/odm_a`.
2. Make a copy and loop-mount it read-write on the device (`mount -t ext4 -o loop,rw`).
3. Add `etc/init/melonds-nano-patch.rc`: mode 0644, owner root, label `u:object_r:vendor_configs_file:s0`. Label the `etc/init` directory the same way. Add [`duo-led.rc`](../charging-light/device/duo-led.rc) for the charging light the same way.
4. Unmount and run `e2fsck -fn` on the copy.
5. Flash it from fastbootd: `adb reboot fastboot`, then `fastboot flash odm <img>`, then `fastboot reboot`.

`/odm` is attached read-only at the device-mapper level, so it can't be edited in place. `adb remount` overlays don't work on this device: GammaOS's first-stage init never mounts the scratch overlay at boot.

## Undo

- **Just the patch:** run `deploy.ps1 -Revert`. This deletes the build in `/data/adb`, and the hook then does nothing.
- **Everything:** also flash `stock-backup/odm_a-device-before-hook.img` with `fastboot flash odm`. It is byte-identical to the 1.5.0 package's `odm.img`.
