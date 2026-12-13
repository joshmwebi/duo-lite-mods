<img src="assets/icon.svg" width="64" height="64" alt="">

# Duo Lite Mods

Tweaks for the **Retroid Pocket Duo Lite** running **GammaOS 1.5**: patches to its
emulators, the boot hooks that install them, and the guides for keeping them through
GammaOS updates. Each mod lives in its own folder with its own README.

## Mods

| Folder | What it does |
|---|---|
| [`melonds-widescreen/`](melonds-widescreen/) | 16:9 widescreen for DS games in melonds-nano, with Pokémon-specific battle edges (after PokeDaisy), a 3D seam fix and time-stretched fast-forward sound. Start with its [README](melonds-widescreen/README.md); [UPDATING](melonds-widescreen/UPDATING.md) covers repatching after a GammaOS update. |
| [`charging-light/`](charging-light/) | Stops charging at 80% (with a switch in the in-game menu), turns the bottom light off from 80% and clears it when it sticks on white. |

**Quick reference:** [SHARING.md](SHARING.md) lists what is changed on the Duo, the settings and camera zoom values, and what is left to do before giving it to someone.

## Local-only folders (not in Git)

These sit at the repo root on the PC and are shared by the mods:

- `melonds-nano/`: the patched melonds-nano source and its build tree
- `.toolchain/`: Android NDK r27c, CMake and ninja
- `stock-backup/`: stock GammaOS binaries, partition images and the source zip each patch is made against

Not included: game ROMs, BIOS/firmware, the toolchain, or stock GammaOS files.

## License

GPL-3.0. See [LICENSE](LICENSE).
