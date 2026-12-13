<img src="../assets/icon.svg" width="64" height="64" alt="">

# melonds-nano widescreen (Pokémon)

Patches for [melonds-nano](https://github.com/TheGammaSqueeze) (GammaOS's build of
[melonDS](https://github.com/melonDS-emu/melonDS)) that add **EXPAND**: a DS game's
overworld 3D is drawn past the top screen's edges, so it fills a wide display instead
of sitting in a 256 x 192 box. The game's own frame stays untouched in the middle.

The idea, and the battle-screen edge handling, come from **PokeDaisy** by lidor30, an
open-source (GPL-3.0) Pokémon player for Android handhelds. The widescreen renderer here
is built into melonds-nano's own Vulkan renderer, and the battle edges are ported from
PokeDaisy's code. This repo is not affiliated with PokeDaisy.

## What's here

| File | What it is |
|---|---|
| `melonds-nano-widescreen.patch` | **The patch that runs on the device.** It applies against stock GammaOS **1.5.1** melonds-nano (the 1.5.0 version is in git history) and adds:<br>- Widescreen 3D in the Vulkan renderer, with side "wings" on the 16:9 top panel<br>- PokeDaisy-style battle edges: HP boxes closed at the 4:3 edge, the scene continued beside the text box, and the platforms and trainer drawn past the edge while they slide in<br>- A 3D seam fix for the black dashes in Platinum's overworld, with an in-game toggle<br>- Fast-forward sound that plays on unbroken at normal pitch (time-stretched) instead of in choppy pieces<br>- The GPU held at 745 MHz or more while a game runs (Stock mode), so play stops dipping to 50 fps<br>- Two fixes for 1.5.1 bugs: loading a Pokémon state no longer hangs, and a state saved while the console slept no longer resumes to black screens |
| `device/melonds-nano-patch.rc` | Boot hook installed on the device's `/odm`: runs the patched build at every boot |
| `UPDATING.md` | How it's installed, and how to repatch after a GammaOS update |
| `PATCH-NOTES.md` | Maintainer map of the patch: each change, how invasive it is, and what the 1.5.1 merge found |
| `pokedaisy-*` | PokeDaisy's original EXPAND sources, kept as the reference the battle-edge logic was ported from (not built) |
| `deploy.ps1` | Builds the patched binary (ARMv8.0) and hot-swaps it onto a GammaOS device over `adb` |

## Building

The local trees live at the **repo root**, not in this folder.

1. Unpack stock GammaOS 1.5.1 `melonds-nano/` (from the GammaOS source zip) into the repo root's `melonds-nano/`.
2. From inside it, run `git apply ../melonds-widescreen/melonds-nano-widescreen.patch`.
3. Put the Android NDK r27c, CMake and `ninja.exe` in the repo root's `.toolchain/`. See `UPDATING.md` for the build settings.
4. Run `.\melonds-widescreen\deploy.ps1` (`-NoRestart` to push only, `-Revert` to go back to the stock binary).

Not included: game ROMs, BIOS/firmware, the toolchain, or stock GammaOS binaries.

## Credits

- **PokeDaisy** by lidor30 (GPL-3.0): the `pokedaisy-*` files and the melonDS hooks in
  the patch are taken from it, lightly adapted. Support the author:
  https://buymeacoffee.com/lidor30g
- [melonDS](https://github.com/melonDS-emu/melonDS) (GPL-3.0) and GammaOS's melonds-nano.

## License

GPL-3.0, the same as melonDS and melonds-nano. See [LICENSE](../LICENSE).
