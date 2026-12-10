<img src="assets/icon.svg" width="64" height="64" alt="">

# MelonDS Pokemon Patch

Patches for [melonds-nano](https://github.com/TheGammaSqueeze) (GammaOS's build of
[melonDS](https://github.com/melonDS-emu/melonDS)) that add **EXPAND**: a DS game's
overworld 3D is drawn past the top screen's edges, so it fills a wide display instead
of sitting in a 256 x 192 box. The game's own frame stays untouched in the middle.

The EXPAND code comes from **PokeDaisy** by lidor30, an open-source (GPL-3.0) Pokémon
player for Android handhelds. This repo only ports its widescreen feature into
melonds-nano; it is not affiliated with PokeDaisy.

## What's here

| File | What it is |
|---|---|
| `pokedaisy-melonds-expand.patch` | Hooks added to melonDS's GPU3D, GPU, NDS and SPU sources |
| `pokedaisy-pk_nds_wide.{h,cpp}` | The EXPAND renderer: re-clips each polygon into slices around the screen and draws them on helper threads |
| `pokedaisy-pk_nds_bnd.cpp` | BananaDS core glue |
| `deploy.ps1` | Builds the patched binary (ARMv8.0) and hot-swaps it onto a GammaOS device over `adb` |

## Building

1. Get the melonds-nano source into `melonds-nano/` (see its `BUILDING.md`).
2. Apply `pokedaisy-melonds-expand.patch` and add the `pokedaisy-*` sources.
3. Put the Android NDK r27c and `ninja.exe` in `.toolchain/`.
4. Run `.\deploy.ps1` (`-NoRestart` to push only, `-Revert` to go back to the stock binary).

Not included: game ROMs, BIOS/firmware, the toolchain, or stock GammaOS binaries.

## Credits

- **PokeDaisy** by lidor30 (GPL-3.0): the `pokedaisy-*` files and the melonDS hooks in
  the patch are taken from it, lightly adapted. Support the author:
  https://buymeacoffee.com/lidor30g
- [melonDS](https://github.com/melonDS-emu/melonDS) (GPL-3.0) and GammaOS's melonds-nano.

## License

GPL-3.0, the same as melonDS and melonds-nano. See [LICENSE](LICENSE).
