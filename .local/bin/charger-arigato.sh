#!/usr/bin/env bash
# Plays a sound and shows a dunst notification when the charger (AC) is
# plugged in, and another when it is unplugged.
SOUND="$HOME/.local/share/sounds/xp-startup-fast.mp3"
UNPLUG_SOUND="$HOME/.local/share/sounds/xp-error.mp3"
AC=/sys/class/power_supply/AC/online
BAT=/sys/class/power_supply/BAT0
NOTIFY_ID=9911                  # plug/unplug notifications replace each other
LOW_ID=9910                     # id used by battery-low-notify
LOW_STATE="${XDG_RUNTIME_DIR:-/tmp}/battery-low-notified"
# Icons, colours and timeout come from the [charger-*] rules in dunstrc.

prev=$(cat "$AC")
udevadm monitor --udev --subsystem-match=power_supply | while read -r _; do
  cur=$(cat "$AC")
  cap=$(cat "$BAT/capacity")
  if [[ "$prev" == 0 && "$cur" == 1 ]]; then
    mpv --no-video --really-quiet "$SOUND" &
    # Clear any low-battery warning; reset it so it fires again on next unplug.
    dunstify -C "$LOW_ID" 2>/dev/null
    rm -f "$LOW_STATE"
    dunstify -u normal -r "$NOTIFY_ID" \
      "Charger connected" "Charging · ${cap}%"
  elif [[ "$prev" == 1 && "$cur" == 0 ]]; then
    mpv --no-video --really-quiet "$UNPLUG_SOUND" &
    dunstify -u normal -r "$NOTIFY_ID" \
      "Charger disconnected" "On battery · ${cap}%"
  fi
  prev=$cur
done
