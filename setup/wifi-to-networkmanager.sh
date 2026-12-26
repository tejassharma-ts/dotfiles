#!/usr/bin/env bash
# Hands Wi-Fi from /etc/network/interfaces (ifupdown) to NetworkManager.
# Reuses the saved network and password. Restores everything if it can't reconnect.
# Usage: sudo bash wifi-to-networkmanager.sh
set -uo pipefail

IFACES=${IFACES:-/etc/network/interfaces}

# value of an option (e.g. wpa-psk) inside the "iface $1" stanza
option() {
  awk -v i="$1" -v o="$2" '
    $1=="iface" {s=($2==i); next}
    $1 ~ /^(auto|allow-.*|mapping|source|source-directory)$/ {s=0}
    s && $1==o {sub(/^[ \t]*[^ \t]+[ \t]+/,""); sub(/[ \t]+$/,""); if ($0 ~ /^".*"$/) $0=substr($0,2,length($0)-2); print; exit}' "$IFACES"
}
# the file with everything about interface $1 commented out
disabled() {
  awk -v i="$1" '
    $1=="iface" {s=($2==i)}
    $1 ~ /^(mapping|source|source-directory)$/ {s=0}
    $1 ~ /^(auto|allow-.*)$/ {
      s=0; keep=$1; hit=0
      for (n=2;n<=NF;n++) if ($n==i) hit=1; else keep=keep" "$n
      if (hit) { print "#nm# " $0; if (keep!=$1) print keep; next }
    }
    s && NF && $1 !~ /^#/ {print "#nm# " $0; next}
    {print}' "$IFACES"
}
[[ ${1:-} == --lib ]] && return 0 2>/dev/null

[[ $EUID == 0 ]] || { echo "Run with sudo."; exit 1; }
wifi=$(basename "$(dirname "$(ls -d /sys/class/net/*/wireless | head -1)")")
ssid=$(option "$wifi" wpa-ssid); psk=$(option "$wifi" wpa-psk)
if [[ -z $ssid || -z $psk ]]; then
  echo "No saved network name and password for $wifi in $IFACES. Nothing was changed."; exit 1
fi

backup=$IFACES.before-networkmanager
profile=/etc/NetworkManager/system-connections/wifi-migrated.nmconnection
[[ -e $backup ]] && { echo "$backup already exists, so this seems to have run before. Nothing was changed."; exit 1; }
cp -p "$IFACES" "$backup" || exit 1

esc() { local v=${1//\\/\\\\}; [[ $v == " "* ]] && v="\\s${v:1}"; printf '%s' "$v"; }
( umask 077; cat > "$profile" <<P
[connection]
id=$ssid
uuid=$(cat /proc/sys/kernel/random/uuid)
type=wifi
interface-name=$wifi
autoconnect=true

[wifi]
mode=infrastructure
ssid=$(esc "${ssid//;/\\;}")

[wifi-security]
key-mgmt=wpa-psk
psk=$(esc "$psk")

[ipv4]
method=auto

[ipv6]
method=auto
P
)

echo "Switching $wifi to NetworkManager. Wi-Fi will drop for a few seconds..."
new=$(disabled "$wifi")
timeout 30 ifdown "$wifi" >/dev/null 2>&1
printf '%s\n' "$new" > "$IFACES"
timeout 30 systemctl restart NetworkManager
sleep 2
timeout 10 nmcli device set "$wifi" managed yes >/dev/null 2>&1

for _ in $(seq 40); do
  if [[ $(timeout 5 nmcli -g GENERAL.STATE device show "$wifi" 2>/dev/null) == 100* ]]; then
    echo "Connected to $ssid through NetworkManager."
    timeout 10 getent hosts deb.debian.org >/dev/null && echo "Internet works." || echo "Connected, but name lookup failed: check /etc/resolv.conf"
    echo "The old settings are in $backup"
    exit 0
  fi
  sleep 1
done

echo "Could not connect. Restoring the old setup..."
nmcli device status
cat "$backup" > "$IFACES"; rm -f "$backup" "$profile"
systemctl restart NetworkManager; sleep 1
ifup "$wifi" && echo "Your old Wi-Fi setup is back."
exit 1
