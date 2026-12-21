#!/usr/bin/env bash

config="$HOME/.config/rofi/power-menu.rasi"

actions=$(printf '%s\n' \
  "<span font='JetBrainsMono Nerd Font 13' rise='-1pt'>󰍁</span>  Lock" \
  "<span font='JetBrainsMono Nerd Font 13' rise='-1pt'>󰐥</span>  Shutdown" \
  "<span font='JetBrainsMono Nerd Font 13' rise='-1pt'>󰜉</span>  Reboot" \
  "<span font='JetBrainsMono Nerd Font 13' rise='-1pt'>󰏦</span>  Suspend" \
  "<span font='JetBrainsMono Nerd Font 13' rise='-1pt'>󰜗</span>  Hibernate" \
  "<span font='JetBrainsMono Nerd Font 13' rise='-1pt'>󰍃</span>  Logout")

# Display logout menu
selected_option=$(echo -e "$actions" | rofi -dmenu -sync -i -markup-rows -config "${config}" || pkill -x rofi)

# Perform actions based on the selected option
case "$selected_option" in
*Lock)
  loginctl lock-session
  ;;
*Shutdown)
  systemctl poweroff
  ;;
*Reboot)
  systemctl reboot
  ;;
*Suspend)
  systemctl suspend-then-hibernate
  ;;
*Hibernate)
  systemctl hibernate
  ;;
*Logout)
  loginctl kill-session "$XDG_SESSION_ID"
  ;;
esac
