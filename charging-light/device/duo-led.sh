#!/system/bin/sh
# Duo Lite charging helper: the bottom light and the 80% charge limit. Started once per boot by /odm/etc/init/duo-led.rc.
#
# Does three things GammaOS 1.5.1 doesn't:
#   1. Turns the bottom light off from OFF_AT percent while charging. It sets Android's own
#      "charging" colour to none, so Android keeps the light off by itself.
#   2. Clears a light stuck on white or grey. Android never uses those colours for the
#      battery. They come from a screen brightness fade that also reaches this light.
#   3. Turns on the charger's own limit: it stops at 80% and starts again at 74%. Those two
#      numbers are fixed in the charger driver; the switch is only on or off. The in-game
#      menu's Performance > Charge Limit sets persist.gammaos.duo.charge_limit:
#        80 (or not set)  limit on
#        once             charge to 100% one time, then back to 80
#        off              no limit
#
# Below OFF_AT the normal colours (red low, yellow charging), the low battery blink and
# GammaOS's own cleanup (gammaos_led.sh) are left alone.

OFF_AT=80        # light goes off at this level
BACK_ON=77       # while still charging, it comes back below this (stops it flickering)
LOW=15           # Android's low battery level (red)
EVERY=5          # seconds between light checks; doesn't wake the Duo from sleep
MENU_EVERY=6     # read the menu's choice every this many checks (30 seconds)

BAT=/sys/class/power_supply/battery
LED=/sys/class/leds
LIMIT=/sys/class/qcom-battery/limit_capacity_charge   # 1 = on; a reboot sets it to 0
CHOICE=persist.gammaos.duo.charge_limit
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

# Waiting on a pipe nobody writes to, instead of running "sleep", starts no new process. That
# keeps this well away from a running game. ("sleep" is the fallback if the pipe can't be made.)
PIPE=/data/adb/duo-led/wait
[ -p $PIPE ] || { rm -f $PIPE; mkfifo -m 600 $PIPE; }
if [ -p $PIPE ]; then
  exec 3<>$PIPE
  pause() { read -r -t $EVERY -u3 nothing; }
else
  pause() { sleep $EVERY; }
fi

turn=0
while :; do
  read -r cap < $BAT/capacity
  read -r st < $BAT/status
  case "$st" in Charging|Full) plugged=1 ;; *) plugged=0 ;; esac

  [ $turn = 0 ] && choice="$(getprop $CHOICE)"
  turn=$(( (turn + 1) % MENU_EVERY ))
  if [ "$choice" = once ] && [ "$cap" -ge 100 ]; then
    # (read again first: the menu may have changed it since)
    choice="$(getprop $CHOICE)"
    [ "$choice" = once ] && setprop $CHOICE 80 && choice=80
  fi
  case "$choice" in once|off) limit=0 ;; *) limit=1 ;; esac
  read -r now < $LIMIT && [ "$now" != $limit ] && echo $limit > $LIMIT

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

  pause
done
