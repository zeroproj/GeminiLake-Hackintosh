#!/bin/bash
# Builds the Unowhy Y13 Mojave install key on Linux.
#     sudo bash make_key_linux.sh <folder with InstallESD.dmg, BaseSystem.dmg, BaseSystem.chunklist>
# Those three files come from "Install macOS Mojave.app/Contents/SharedSupport" (10.14.0, build 18A391).
# Needs: parted, dosfstools (mkfs.vfat), python3, coreutils.  Debian/Ubuntu: sudo apt install parted dosfstools python3
set -euo pipefail
cd "$(dirname "$0")"
SRC="${1:-}"
VOL=Y13MOJAVE

[ "$(id -u)" = 0 ] || { echo "Run it with sudo: sudo bash make_key_linux.sh <folder>"; exit 1; }
[ -n "$SRC" ] || { echo "Usage: sudo bash make_key_linux.sh <folder with InstallESD.dmg, BaseSystem.dmg, BaseSystem.chunklist>"; exit 1; }
for f in InstallESD.dmg BaseSystem.dmg BaseSystem.chunklist; do [ -f "$SRC/$f" ] || { echo "Missing: $SRC/$f"; exit 1; }; done
for t in parted mkfs.vfat python3 sha256sum split lsblk wipefs; do command -v $t >/dev/null || { echo "Missing tool: $t"; exit 1; }; done
[ -d EFI/OC ] || { echo "EFI/OC missing in this folder"; exit 1; }
[ -x tools/macserial.linux ] || { echo "tools/macserial.linux missing (see README)"; exit 1; }

echo "Checking the installer files (10.14.0, build 18A391 only)..."
(cd "$SRC" && sha256sum -c "$OLDPWD/tools/mojave-18A391.sha256") || { echo "These are not the 10.14.0 (18A391) files."; exit 1; }

echo; echo "Single boot: macOS only, the whole internal disk is erased, the Y13 starts straight into macOS."
echo "Dual boot: macOS next to Windows, on a partition named MOJAVE you create first (see README), with a boot menu."
read -rp "single or dual? " MODE
[ "$MODE" = single ] || [ "$MODE" = dual ] || { echo "Type single or dual."; exit 1; }

echo; echo "USB disks:"; lsblk -d -o NAME,SIZE,MODEL,TRAN | awk 'NR==1 || /usb/'
read -rp "USB key to ERASE (for example sdb): " DISK
[[ "$DISK" =~ ^(sd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+)$ ]] || { echo "Not a disk name."; exit 1; }
[ "$(lsblk -dno TRAN "/dev/$DISK")" = usb ] || { echo "/dev/$DISK is not a USB disk, refusing."; exit 1; }
[ "$(lsblk -dbno SIZE "/dev/$DISK")" -ge 7200000000 ] || { echo "The key must be 8 GB or more."; exit 1; }
lsblk -o NAME,SIZE,MODEL,LABEL "/dev/$DISK"
read -rp "Everything on /dev/$DISK will be erased. Type ERASE: " A; [ "$A" = ERASE ] || exit 1

echo "[1/4] Erasing the key (FAT32)"
umount "/dev/$DISK"* 2>/dev/null || true
wipefs -a "/dev/$DISK" >/dev/null
parted -s "/dev/$DISK" mklabel msdos mkpart primary fat32 1MiB 100% set 1 boot on
partprobe "/dev/$DISK" 2>/dev/null || true
command -v udevadm >/dev/null && udevadm settle 2>/dev/null || true
P=/dev/${DISK}1; [ -b "$P" ] || P=/dev/${DISK}p1
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -b "$P" ] && break; sleep 1; done
[ -b "$P" ] || { echo "Partition $P did not appear."; exit 1; }
mkfs.vfat -F 32 -n "$VOL" "$P" >/dev/null
K=$(mktemp -d); mount "$P" "$K"
trap 'sync; umount "$K" 2>/dev/null; rmdir "$K" 2>/dev/null' EXIT

echo "[2/4] OpenCore and configs"
cp -r EFI "$K/EFI"
mkdir -p "$K/install"
python3 -I tools/make-config.py "$MODE" "$K/EFI/OC/config.plist" "$K/install/config-internal.plist"
echo "$MODE" > "$K/install/mode"
cp key/install.sh key/firstboot.sh key/org.y13.firstboot.plist "$K/install/"
cp -R key/fkeys "$K/install/fkeys"

echo "[3/4] Recovery (BaseSystem)"
mkdir -p "$K/com.apple.recovery.boot"
cp "$SRC/BaseSystem.dmg" "$SRC/BaseSystem.chunklist" "$K/com.apple.recovery.boot/"

echo "[4/4] Installer image, in 1.5 GB parts (FAT32 truncates files over 2 GB) - about 10 minutes"
stat -c %s "$SRC/InstallESD.dmg" > "$K/install/InstallESD.size"
split -b 1500m "$SRC/InstallESD.dmg" "$K/install/InstallESD.part_"
sync
echo; echo "Key ready. Next: README, step 3."
