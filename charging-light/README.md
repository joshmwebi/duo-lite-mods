# Charging light and 80% charge limit

Made for GammaOS 1.5.1 on the Duo Lite:

- Stops charging at 80%, to save wear on the battery. The in-game menu can turn that off.
- Turns the bottom light off from 80% while charging, and clears it when it gets stuck on white.

## Charge limit

Hold Power in a DS game, then **Performance > Charge Limit**:

| Choice | What it does |
|---|---|
| 80% (default) | Stops at 80%, starts again at 74% |
| Full Once | Charges to 100% one time, then goes back to 80% |
| Off | Always charges to 100% |

A change takes up to 30 seconds. The choice is kept in `persist.gammaos.duo.charge_limit`
(`80`, `once` or `off`), so it can also be set over `adb`.

It uses the charger driver's own switch, `/sys/class/qcom-battery/limit_capacity_charge`,
which GammaOS leaves off. It takes 1 or 0, not a percentage: 80 and 74 are fixed in the
driver (`status_change_work` in `qpnp-smb5-main.ko`). At the limit the battery current reads 0
and the Duo runs from USB. A game can need more than a PC's USB port gives, and then the
battery still drains slowly while plugged in. A reboot sets the switch to 0, and the helper
sets it again.

Tested 2026-12-12 at 100%: on, off, Full Once and after a reboot. The stop at 80% and the
restart at 74% come from reading the driver and haven't been watched happening.

## Light

| While charging | Stock | With this |
|---|---|---|
| 15% or less | Red | Red |
| 16 to 79% | Yellow | Yellow |
| 80 to 89% | Yellow | Off |
| 90 to 99% | Green | Off |
| 100% | Off, or stuck white | Off |

If the level drops while still plugged in, the light comes back below 77%. The low battery
blink, the **Battery LED** menu option and GammaOS's own cleanup still work.

## Why the light needs a helper

- Android's 90% point is fixed in its code (`LineageBatteryLights.calcLights`), so no setting
  can make it 80.
- The stuck white light is a GammaOS bug: a screen brightness fade is also sent to this light
  (`vendor.qti.lights: colorRGB` climbing to `FFFFFFFF` in logcat). GammaOS's cleanup skips
  it while the Duo is plugged in.

## Parts

| File here | On the Duo | What it does |
|---|---|---|
| `device/duo-led.sh` | `/data/adb/duo-led/duo-led.sh` | The helper, for the light and the limit. Checks every 5 seconds and uses about 0.2% of one CPU core. |
| `device/duo-led.rc` | `/odm/etc/init/duo-led.rc` | Starts it after boot. |
| `../melonds-widescreen/melonds-nano-widescreen.patch` | The patched emulator | The menu row. It only shows while the helper is running. |

To change the light's level, edit `OFF_AT` and `BACK_ON` in the script, push it and reboot. Nothing
needs flashing for that. It also has `battery_light_full_color` set to 0 as a backup, which
turns the light off from 90% even if the helper isn't running.

## Installing

Same steps as the widescreen hook: see "Reinstall the boot hook" in
[UPDATING.md](../melonds-widescreen/UPDATING.md). Put both `.rc` files in the same image.

## Undo, or after a GammaOS update that replaces `/odm`

Such an update removes the hook but keeps the two settings, so the light could stay off at
every level except low. Put Android's normal colours back:

    settings --lineage put system battery_light_medium_color -256
    settings --lineage put system battery_light_full_color -16711936

Then delete `/data/adb/duo-led` and reboot. That also ends the charge limit.

**Never use `settings --lineage delete`.** On GammaOS 1.5.1 it crashes Android's
`system_server` (a null pointer in `InputSettingsObserver`) and restarts Android.
