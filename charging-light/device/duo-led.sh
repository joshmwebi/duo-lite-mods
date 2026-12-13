#!/system/bin/sh
# Duo Lite charging light helper. Started once per boot by /odm/etc/init/duo-led.rc.
#
# Does two things GammaOS 1.5.1 doesn't:
#   1. Turns the bottom light off from OFF_AT percent while charging. It sets Android's own
#      "charging" colour to none, so Android keeps the light off by itself.
#   2. Clears a light stuck on white or grey. Android never uses those colours for the
#      battery. They come from a screen brightness fade that also reaches this light.
#
# Below OFF_AT the normal colours (red low, yellow charging), the low battery blink and
# GammaOS's own cleanup (gammaos_led.sh) are left alone.

OFF_AT=80        # light goes off at this level
BACK_ON=77       # while still charging, it comes back below this (stops it flickering)
LOW=15           # Android's low battery level (red)
EVERY=5          # seconds between checks; doesn't wake the Duo from sleep

BAT=/sys/class/power_supply/battery
LED=/sys/class/leds
KEY=battery_light_medium_color
YELLOW=-256      # Android's normal charging colour (0xffffff00)
# Always write a value to KEY. Never "settings --lineage delete": on GammaOS 1.5.1 that
# crashes Android's system_server (a null pointer in InputSettingsObserver).

set_rgb() {
  echo "$1" > $LED/red/brightness
  echo "$2" > $LED/green/brightness
  echo "$3" > $LED/blue/brightness
}

# What Android has now: "0" means we already turned the charging colour off.
[ "$(settings --lineage get system $KEY 2>/dev/null)" = "0" ] && off=1 || off=0

while :; do
  read -r cap < $BAT/capacity
  read -r st < $BAT/status
  case "$st" in Charging|Full) plugged=1 ;; *) plugged=0 ;; esac

  want=$off
  if [ "$cap" -ge $OFF_AT ]; then want=1
  elif [ $plugged = 0 ] || [ "$cap" -lt $BACK_ON ]; then want=0
  fi
  if [ $want != $off ]; then
    if [ $want = 1 ]; then
      settings --lineage put system $KEY 0 && off=1
    else
      settings --lineage put system $KEY $YELLOW && off=0
    fi
  fi

  read -r r < $LED/red/brightness
  read -r g < $LED/green/brightness
  read -r b < $LED/blue/brightness
  if [ "$r" != 0 ] && [ "$r" = "$g" ] && [ "$g" = "$b" ]; then
    if [ $plugged = 0 ] || [ $off = 1 ] || [ "$(getprop persist.gammaos.led_mode)" = "off" ]; then
      set_rgb 0 0 0
    elif [ "$cap" -le $LOW ]; then
      set_rgb 255 0 0
    else
      set_rgb 255 255 0
    fi
  fi

  sleep $EVERY
done
