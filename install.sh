#!/bin/bash
# Install the r92su driver with DKMS, so it is rebuilt for every new kernel.
#   sudo ./install.sh          install and load
#   sudo ./install.sh remove   unload and uninstall
set -e
[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
V=$(sed -n 's/^PACKAGE_VERSION="\(.*\)"/\1/p' dkms.conf); K=$(uname -r)
command -v dkms >/dev/null || { echo "dkms is missing. Debian/Ubuntu: sudo apt install dkms"; exit 1; }

uninstall() {
  if dkms status "r92su/$V" | grep -q .; then dkms remove "r92su/$V" --all; fi
  rm -rf "/usr/src/r92su-$V"
}
if [ "$1" = remove ]; then modprobe -r r92su || true; uninstall; echo "Removed."; exit 0; fi

[ -e "/lib/modules/$K/build" ] || { echo "Kernel headers are missing. Debian/Ubuntu: sudo apt install linux-headers-$K"; exit 1; }
ls /lib/firmware/rtlwifi/rtl8712u.bin* >/dev/null 2>&1 ||
  echo "Warning: firmware rtlwifi/rtl8712u.bin not found. Install your distribution's linux-firmware package."

uninstall
dkms add .
dkms install "r92su/$V" -k "$K"
modprobe -r r92su 2>/dev/null || true
modprobe r92su
echo "Installed and loaded. Plug in the adapter and pick a network in your WiFi menu."
