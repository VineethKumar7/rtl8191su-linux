# RTL8191SU / RTL8188SU / RTL8192SU USB WiFi driver for new Linux kernels

**Did your old Realtek USB WiFi adapter stop working after a kernel update?**
Linux removed its driver (`r8712u`) after 6.12. This repository has a driver
(`r92su`) that works on newer kernels, with an install script.

Made for the **iBall Baton 300M** (`0bda:8172`), but the driver covers 87 USB IDs.

## Is this for my adapter?

Run `lsusb` and look for a Realtek RTL8188SU, RTL8191SU or RTL8192SU, for example:

```
ID 0bda:8172 Realtek Semiconductor Corp. RTL8191SU 802.11n WLAN Adapter
```

The full list of IDs is in [`usb.c`](usb.c). You need kernel 6.13 or newer
(`uname -r`); 6.12 and older can still have `r8712u`.

## Quick install (Debian/Ubuntu)

```sh
sudo apt install git dkms linux-headers-$(uname -r) linux-firmware
git clone https://github.com/VineethKumar7/rtl8191su-linux
cd rtl8191su-linux
sudo ./install.sh
```

Then pick your network in the WiFi menu. To undo it: `sudo ./install.sh remove`.
On Debian the firmware package is called `firmware-realtek`. With Secure Boot
on, read the note under "Install with DKMS" below first.

## Make it the main WiFi

For a laptop whose built-in WiFi is unreliable (needs NetworkManager). Connect
the adapter to your network once, then:

```sh
sudo ./install.sh main        # undo: sudo ./install.sh main off
```

Traffic then uses the adapter whenever it is connected, and the built-in WiFi
stays as backup. It also sets `arp_ignore`/`arp_announce`: with two WiFi devices
on one network, either one can answer for the other's address, which looks like
packet loss on the adapter.

## Tested here

One iBall Baton 300M (`0bda:8172`) on Ubuntu, kernel 7.0.0-44, x86_64, 2026-12-22:

| Check | Result |
|---|---|
| Load, scan, unload, reload | works, no kernel warnings |
| WPA2 login, DHCP, HTTPS | works, connected in 6 s |
| Packet loss | 0 of 100 pings |
| Upload | 18 Mbit/s (same as the laptop's built-in WiFi) |
| Download | **7 Mbit/s** (built-in 5 GHz WiFi: 65 Mbit/s) |

Speeds are from a single short run. The slow download is not explained yet.
**Not tested:** WPA3, long runs. Version 0.2 reloads the driver around system
sleep; that is not tested on hardware yet. There is no hotspot (AP) mode.

## If something goes wrong

- Kernel messages: `sudo dmesg | grep -iE "r92su|usb"`
- `error -71` or `unable to enumerate USB device`: bad USB contact. Plug it in
  again or try another port.
- Trouble connecting: options to try are `noht=1` (no 802.11n packet
  aggregation) and `norxagg=1` (no USB receive bundling). Not tested here:
  `sudo modprobe -r r92su && sudo modprobe r92su noht=1`
- Computer freezes: unplug the adapter, reboot, then `sudo ./install.sh remove`.

## Credits

The driver is not mine. Christian Lamparter wrote it
([chunkeey/rtl8192su](https://github.com/chunkeey/rtl8192su)), and Jorge Szabo
ported it to current kernels
([jorgecszabo/rtl8192su](https://github.com/jorgecszabo/rtl8192su)). Their full
history is kept here. This repository adds one memory fix in `usb.c`, the
install script, this guide and the test results above, also made with an AI
assistant.

---

# Notes from the upstream port

An out-of-tree cfg80211 driver for Realtek's RTL8188SU, RTL8191SU and RTL8192SU
USB Wi-Fi chips (87 USB IDs, see `usb.c`), installable with DKMS. These are
common, cheap 802.11n dongles. The kernel's staging driver for them, `r8712u`,
was removed after Linux 6.12, so newer kernels have no driver for them at all.

This is Christian Lamparter's r92su driver from
[chunkeey/rtl8192su](https://github.com/chunkeey/rtl8192su) (as of `1f09c7a`,
2017), ported to current kernels. The firmware does the 802.11 work, and the
driver implements station mode (`.connect`, `.scan` and the rest).

## Status and support

A hobby project, published as is.

- **Where it runs:** one dongle (`0bda:8171`) so far, on
  - an ARM board (PandaBoard, Linux 6.18): about an hour of on-board testing,
    then hours of streaming in a network speaker appliance;
  - x86_64 (Fedora 44, Linux 7.2.13): works, tested briefly.
- **Kernels:** 6.13 and newer (older kernels: use `r8712u`). Tested on 6.18 and
  7.2; 6.13 to 6.17 are untested.
- **Known gaps** are listed in [PORTING.md](PORTING.md). Among them: no AP mode,
  no hardware crypto, and WEP/TKIP, IBSS and roaming are untested.
- **No support promised.** Issues and patches are read eventually. New kernel
  releases may break the build until someone fixes it.
- **How it was made:** the port and its fixes were written with an AI assistant
  (Claude), checked against `r8712u` and tested on the hardware above, but not
  reviewed line by line. It runs in your kernel, where a bug can crash or hang
  the machine. Keep that in mind on a computer you care about.

## Requirements

- Kernel headers for the running kernel (Fedora: `kernel-devel`, Debian/Ubuntu:
  `linux-headers-$(uname -r)`, Arch: `linux-headers`).
- A kernel with `CONFIG_USB`, `CONFIG_CFG80211`, `CONFIG_CRYPTO_LIB_ARC4`,
  `CONFIG_CRYPTO_CCM` and `CONFIG_CRYPTO_AES`. Distribution kernels have them.
- The firmware `rtlwifi/rtl8712u.bin`, from linux-firmware (installed on most
  distributions; on Fedora it's in the `realtek-firmware` package).

## Install with DKMS

From a clone of this repository:

```sh
sudo dkms add .
sudo dkms build r92su/0.1
sudo dkms install r92su/0.1
```

DKMS then rebuilds the driver for each new kernel. The version (`0.1`) is
`PACKAGE_VERSION` in `dkms.conf`. To remove it again:

```sh
sudo dkms remove r92su/0.1 --all
```

**Secure Boot:** a kernel with Secure Boot enforced only loads signed modules.
DKMS signs the driver with a local key, which you have to enroll once (on most
distributions `mokutil --import` with the key DKMS reports, then a reboot to
confirm it).

## Build by hand

```sh
make                          # against the running kernel's headers
make KDIR=/path/to/kernel/build
make R92SU_WERROR=1           # treat warnings as errors
```

This only builds `r92su.ko`; it doesn't install or load it.

## License

GPL-2.0-only, as the source files' headers state.
