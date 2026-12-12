# Keeping the patch through GammaOS updates

## How it is installed on the device

- The patched build is at `/data/adb/melonds-nano/melonds-nano-armv80`.
- A boot hook, [`device/melonds-nano-patch.rc`](device/melonds-nano-patch.rc), sits at `/odm/etc/init/` on the device. After every boot it bind-mounts that build over GammaOS's `/system/bin/melonds-nano-armv80`.
- Rebuilds only replace the file in `/data/adb` (`deploy.ps1`). The hook never has to be touched again.

## What a GammaOS update does

The installer reflashes `/odm`, which removes the hook, so the device runs GammaOS's own melonds-nano. This is deliberate: an old patched build never runs on a newer GammaOS. Nothing breaks; the game just goes back to stock 4:3 until it is repatched.

## Repatching (ask an agent: "GammaOS updated, repatch melonds-nano per UPDATING.md")

Our changes live in [`melonds-nano-widescreen.patch`](melonds-nano-widescreen.patch). It is made against the **stock GammaOS 1.5.0** melonds-nano. That base source zip is kept in the repo root's `stock-backup/GammaOS-1.5.0-sources-43615c280cd4b293.zip`, because a new GammaOS package replaces `C:\GammaOS`.

### 1. Three-way merge

In a temporary git repo:

1. Commit the stock 1.5.0 `GammaOS-1.5.0-sources/melonds-nano/` as the base.
2. Branch `ours`: apply the patch with `git apply`, then commit.
3. Branch `theirs` from the base: replace the tree with the new version's `melonds-nano/` from `C:\GammaOS\source\GammaOS-<new>-sources-*.zip`, then commit.
4. Merge `theirs` into `ours` and resolve any conflicts. [`PATCH-NOTES.md`](PATCH-NOTES.md) maps every change, says which ones run with widescreen off, and lists the conflicts expected with 1.5.1 (it has its own seam fix). Our edits are in:
   - `core/src/GPU*_Vulkan.*` and its shaders
   - the `frontend/` presenter, settings and menu
   - the `src/GPU3D.*` part of `patches/0003-video.patch`

### 2. Build

1. Replace the repo root's `melonds-nano/` with the merged tree.
2. Assemble `.build/src` the way `tools/source-tree.sh stage` does: copy `upstream/melonDS`, apply `patches/*.patch` with `patch -p1`, then overlay `core/`. There is no rsync on Windows.
3. Configure `.build/build-armv80`. Settings that differ from the defaults:
   - Generator `Ninja`, `CMAKE_MAKE_PROGRAM=.toolchain/ninja.exe`, CMake from `.toolchain/cmake-3.31.6-windows-x86_64`
   - `CMAKE_TOOLCHAIN_FILE=.toolchain/android-ndk-r27c/build/cmake/android.toolchain.cmake`, `ANDROID_ABI=arm64-v8a`, `ANDROID_PLATFORM=android-30`, `CMAKE_BUILD_TYPE=Release`
   - `BUILD_MELONDS_NANO=ON`, `BUILD_QT_SDL=OFF`, `ENABLE_VKRENDERER=ON`, `ENABLE_OGLRENDERER=OFF`, `ENABLE_JIT=ON`, `USE_VCPKG=OFF`, `MELONDS_STRIP=ON`, `MELONDS_NANO_DIR=<repo>/melonds-nano`
   - C and C++ flags: `-march=armv8-a+crc+aes+sha2 -mtune=cortex-a55 -DMELONDS_NANO_ARMV80=1` (the Duo Lite has no LSE atomics)
4. Regenerate the patch against the **new** stock version and replace the base zip in `stock-backup/` with the new one.

### 3. Deploy and test

1. Run `deploy.ps1`.
2. Test on the device:
   - Overworld: no black dashes at normal speed or during fast-forward.
   - Battle: HP boxes closed at the 4:3 edge, scene continued beside the text box.
3. Before loading any test states, save the player's state to a spare slot. Loading a state rewrites the `.sav` on disk.

### 4. Reinstall the boot hook (once per GammaOS update)

1. Back up the device's new `odm`: `dd if=/dev/block/mapper/odm_a`.
2. Make a copy and loop-mount it read-write on the device (`mount -t ext4 -o loop,rw`).
3. Add `etc/init/melonds-nano-patch.rc`: mode 0644, owner root, label `u:object_r:vendor_configs_file:s0`. Label the `etc/init` directory the same way.
4. Unmount and run `e2fsck -fn` on the copy.
5. Flash it from fastbootd: `adb reboot fastboot`, then `fastboot flash odm <img>`, then `fastboot reboot`.

`/odm` is attached read-only at the device-mapper level, so it can't be edited in place. `adb remount` overlays don't work on this device: GammaOS's first-stage init never mounts the scratch overlay at boot.

## Undo

- **Just the patch:** run `deploy.ps1 -Revert`. This deletes the build in `/data/adb`, and the hook then does nothing.
- **Everything:** also flash `stock-backup/odm_a-device-before-hook.img` with `fastboot flash odm`. It is byte-identical to the 1.5.0 package's `odm.img`.
