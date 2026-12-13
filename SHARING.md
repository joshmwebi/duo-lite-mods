# What's on my Duo, and how to share it

Quick reference, written 2026-12-12 for GammaOS 1.5.1 on a Retroid Pocket Duo Lite.
The details behind each change are in
[melonds-widescreen/PATCH-NOTES.md](melonds-widescreen/PATCH-NOTES.md).

## What comes with the emulator and what doesn't

| Part | Where it lives | Automatic for someone else? |
|---|---|---|
| GPU held at 745 MHz or more in games (stops the dips to 50 fps) | Code: `frontend/GpuBusHold.cpp` | Yes |
| Black line (seam) fix | Code: `core/src/GPU3D_Vulkan.cpp` | Yes, on by default |
| Speed-up sound at normal pitch | Code: `frontend/Audio.cpp` | Yes |
| Widescreen | Code, with a setting | Included, but **off** by default |
| 200% speed-up, 2x resolution | Settings on my Duo only | No |
| Zoomed-out camera | 6 values edited in my Platinum ROM | No |

## My settings

These are Android properties, all starting with `persist.gammaos.melonds_nano.`:

| Setting | Mine | Built-in default |
|---|---|---|
| `widescreen_3d` | 1 | 0 |
| `ff_limit` (speed-up, %) | 200 | 300 |
| `scale` (resolution) | 2 | 4 |
| `seam_fix_3d` and `seam_join` | 1 | 1 |

The defaults are in `kTable` in `melonds-nano/frontend/Settings.cpp`.

## Changing the GPU speed

Edit `kFloorHz` in `frontend/GpuBusHold.cpp` and rebuild. It must be a speed the GPU has
(320, 465, 600, 745, 820, 900 or 950 MHz on the Duo Lite), otherwise the fix does nothing.
It only acts in GammaOS's Stock performance mode.

## The Platinum camera zoom

This pulls the normal outdoor camera back 20%. Indoor rooms, caves and battles use other
presets. It is for Pokemon Platinum (USA), 128 MB, with these MD5s:

- Original: `37abba5e5fa98a393a8a32e52e4655e8`
- Zoomed: `d0b36ccfc82307141dc36e1ef6c900c7`

Each value is 4 bytes, little-endian, and holds the number times 4096.

| Camera | Value | ROM offset | Original bytes | Zoomed bytes | Number |
|---|---|---|---|---|---|
| Default outdoor | Distance | `0x179364` | `c1ae2900` | `e8043200` | 666.9 to 800.3 |
| Default outdoor | Near clip | `0x179374` | `00600900` | `138b0d00` | 150 to 216.7 |
| Default outdoor | Far clip | `0x179378` | `00403800` | `27964400` | 900 to 1097.4 |
| Wide outdoor | Distance | `0x17946c` | `553d2a00` | `00b03200` | 675.8 to 811 |
| Wide outdoor | Near clip | `0x17947c` | `00600e00` | `55991200` | 230 to 297.6 |
| Wide outdoor | Far clip | `0x179480` | `00704600` | `abe25200` | 1127 to 1326.2 |

To undo it, put the original bytes back, or copy the untouched ROM from the Duo's SD card:
`GammaOS-backup-2026-12-11/sdcard/ROMs/nds/`. Saves work with either ROM. An old savestate
can keep showing the old camera until you walk through a door.

## Before giving it to someone

Not done yet:

1. **Build in the defaults:** widescreen on, 200% and 2x, so nobody has to set them.
2. **Make a zoom patch file** (IPS or BPS) from the table above. Never send the ROM itself.
3. **Make an installer with an undo.** Today it takes a PC, root over `adb`, `deploy.ps1`
   and installing the boot hook by hand (see
   [UPDATING.md](melonds-widescreen/UPDATING.md)).

Keep in mind:

- It has only been tested on a Duo Lite with GammaOS 1.5.1, mostly with Pokemon Platinum.
- A GammaOS update can need a repatch.
- melonDS is GPL-3.0, so anyone who gets the built emulator must be offered its source.
