#!/bin/bash
# Install the r92su driver with DKMS, so it is rebuilt for every new kernel.
#   sudo ./install.sh            install (or update) and load
#   sudo ./install.sh main       make the adapter the main WiFi (NetworkManager)
#   sudo ./install.sh main off   undo that
#   sudo ./install.sh remove     unload and uninstall
set -e
[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
V=$(sed -n 's/^PACKAGE_VERSION="\(.*\)"/\1/p' dkms.conf); K=$(uname -r)
SYSCTL=/etc/sysctl.d/90-r92su.conf
NET=${R92SU_SYS_NET:-/sys/class/net}   # overridable for tests

find_iface() {
  local d
  for d in "$NET"/*; do
    if [ "$(basename "$(readlink -f "$d/device/driver")")" = r92su ]; then basename "$d"; return; fi
  done
}

activate() {   # apply the new settings; try again if the driver was not ready
  local i
  for i in 1 2 3; do
    if nmcli connection up "$1" ifname "$2"; then return 0; fi
    sleep 5
  done
  echo "Settings saved, but $2 did not reconnect. Pick your network in the WiFi menu."
  exit 1
}

main_wifi() {
  command -v nmcli >/dev/null || { echo "This needs NetworkManager (nmcli)."; exit 1; }
  local ifc="" uuid="" state="" i
  # Wait until it is fully connected (state 100). Restarting the connection
  # while it is still being set up makes the driver fail the WPA handshake,
  # and NetworkManager then gives up on the network.
  for i in $(seq 1 45); do
    ifc=$(find_iface); state=""
    [ -z "$ifc" ] || state=$(nmcli -g GENERAL.STATE device show "$ifc" 2>/dev/null || true)
    case "$state" in 100*) break ;; esac
    sleep 1
  done
  [ -n "$ifc" ] || { echo "Adapter not found. Plug it in and try again."; exit 1; }
  case "$state" in
    100*) uuid=$(nmcli -g GENERAL.CON-UUID device show "$ifc") ;;
    *) echo "$ifc is not connected. Pick your network in the WiFi menu first, then run this again."; exit 1 ;;
  esac

  if [ "$1" = off ]; then
    nmcli connection modify "$uuid" connection.autoconnect-priority 0 \
      connection.autoconnect-retries -1 ipv4.route-metric -1 ipv6.route-metric -1
    if [ -e "$SYSCTL" ]; then
      rm -f "$SYSCTL"
      sysctl -q -w net.ipv4.conf.all.arp_ignore=0 net.ipv4.conf.all.arp_announce=0
    fi
    activate "$uuid" "$ifc"
    echo "$ifc is no longer preferred."
    return
  fi

  # Two WiFi devices on one network: without this either one answers for the
  # other's address, replies arrive on the wrong device and look lost.
  printf '%s\n' "# r92su: keep two network devices on the same network apart" \
    "net.ipv4.conf.all.arp_ignore = 1" "net.ipv4.conf.all.arp_announce = 2" > "$SYSCTL"
  sysctl -q -p "$SYSCTL"
  nmcli connection modify "$uuid" connection.interface-name "$ifc" \
    connection.autoconnect yes connection.autoconnect-priority 10 \
    connection.autoconnect-retries 0 ipv4.route-metric 100 ipv6.route-metric 100
  activate "$uuid" "$ifc"
  echo "$ifc is now the main WiFi for this network. Other connections stay as backup."
}

uninstall() {   # every version, so an update doesn't leave the old one behind
  local v
  for v in $(dkms status r92su | sed -n 's|^r92su[/,] *\([^,: ]*\).*|\1|p' | sort -u); do
    dkms remove "r92su/$v" --all
    rm -rf "/usr/src/r92su-$v"
  done
}

case "$1" in
  main) main_wifi "$2"; exit 0 ;;
  "" | remove) ;;
  *) echo "Usage: sudo ./install.sh [main [off] | remove]"; exit 1 ;;
esac

command -v dkms >/dev/null || { echo "dkms is missing. Debian/Ubuntu: sudo apt install dkms"; exit 1; }
if [ "$1" = remove ]; then
  modprobe -r r92su || true
  uninstall
  rm -f "$SYSCTL"
  echo "Removed."; exit 0
fi

[ -e "/lib/modules/$K/build" ] || { echo "Kernel headers are missing. Debian/Ubuntu: sudo apt install linux-headers-$K"; exit 1; }
ls /lib/firmware/rtlwifi/rtl8712u.bin* >/dev/null 2>&1 ||
  echo "Warning: firmware rtlwifi/rtl8712u.bin not found. Install your distribution's linux-firmware package."

uninstall
rm -rf "/usr/src/r92su-$V"
dkms add .
dkms install "r92su/$V" -k "$K"
modprobe -r r92su 2>/dev/null || true
modprobe r92su
echo "Installed and loaded. Plug in the adapter and pick a network in your WiFi menu."
