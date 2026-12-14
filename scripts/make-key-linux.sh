#!/bin/bash
# Cria o pendrive de instalação do Mojave para o NHJ-W11H-CE2 (N4020), no Linux.
# Derivado de make_key_linux.sh do mojave-unowhy-y13 (BSD-3-Clause, Copyright (c) 2026 3CatSpam).
#     sudo bash scripts/make-key-linux.sh <pasta com InstallESD.dmg, BaseSystem.dmg, BaseSystem.chunklist> [debug|release]
# Pré-requisitos: EFI gerada por scripts/build-efi.py (EFI/<perfil>/EFI), parted, dosfstools, python3.
# Segurança: só aceita disco USB, >= 8 GB, recusa mmcblk*/nvme* e o disco do sistema; exige digitar ERASE.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-}"; PROFILE="${2:-debug}"
VOL=GLKMOJAVE
EFI_SRC="$ROOT/EFI/$PROFILE/EFI"

[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
[ -n "$SRC" ] || { echo "Uso: sudo bash $0 <pasta-18A391> [debug|release]"; exit 1; }
for f in InstallESD.dmg BaseSystem.dmg BaseSystem.chunklist; do [ -f "$SRC/$f" ] || { echo "Falta: $SRC/$f"; exit 1; }; done
for t in parted mkfs.vfat python3 sha256sum split lsblk wipefs; do command -v $t >/dev/null || { echo "Falta ferramenta: $t"; exit 1; }; done
[ -f "$EFI_SRC/OC/config.plist" ] || { echo "EFI $PROFILE não gerada: rode scripts/build-efi.py $PROFILE <dir-OC>"; exit 1; }

echo "Verificando arquivos do instalador (somente 10.14.0 / 18A391)..."
(cd "$SRC" && sha256sum -c "$ROOT/installer/mojave-18A391.sha256") || { echo "Não são os arquivos do 18A391."; exit 1; }

SYSDISK=$(lsblk -no PKNAME "$(findmnt -no SOURCE /boot/efi)" 2>/dev/null || true)
echo; echo "Discos USB:"; lsblk -d -o NAME,SIZE,MODEL,TRAN | awk 'NR==1 || /usb/'
read -rp "Pendrive a APAGAR (ex.: sdb): " DISK
[[ "$DISK" =~ ^sd[a-z]+$ ]] || { echo "Nome inválido (só sdX é aceito)."; exit 1; }
[ "$DISK" != "$SYSDISK" ] || { echo "Esse é o disco do sistema, recusado."; exit 1; }
[ "$(lsblk -dno TRAN "/dev/$DISK")" = usb ] || { echo "/dev/$DISK não é USB, recusado."; exit 1; }
[ "$(lsblk -dbno SIZE "/dev/$DISK")" -ge 7200000000 ] || { echo "O pendrive precisa ter 8 GB ou mais."; exit 1; }
lsblk -o NAME,SIZE,MODEL,LABEL,FSTYPE "/dev/$DISK"
read -rp "Tudo em /dev/$DISK será apagado. Digite ERASE: " A; [ "$A" = ERASE ] || exit 1

echo "[1/4] Apagando o pendrive (FAT32)"
umount "/dev/$DISK"* 2>/dev/null || true
wipefs -a "/dev/$DISK" >/dev/null
parted -s "/dev/$DISK" mklabel msdos mkpart primary fat32 1MiB 100% set 1 boot on
partprobe "/dev/$DISK" 2>/dev/null || true
command -v udevadm >/dev/null && udevadm settle 2>/dev/null || true
P=/dev/${DISK}1
for _ in $(seq 10); do [ -b "$P" ] && break; sleep 1; done
[ -b "$P" ] || { echo "Partição $P não apareceu."; exit 1; }
mkfs.vfat -F 32 -n "$VOL" "$P" >/dev/null
K=$(mktemp -d); mount "$P" "$K"
trap 'sync; umount "$K" 2>/dev/null; rmdir "$K" 2>/dev/null' EXIT

echo "[2/4] OpenCore ($PROFILE)"
cp -r "$EFI_SRC" "$K/EFI"
mkdir -p "$K/install"
# config do SSD externo = mesma do pendrive (fase de diagnóstico)
cp "$EFI_SRC/OC/config.plist" "$K/install/config-internal.plist"
echo external > "$K/install/mode"
cp "$ROOT/installer/key/install.sh" "$ROOT/installer/key/firstboot.sh" "$ROOT/installer/key/org.y13.firstboot.plist" "$K/install/"
cp -R "$ROOT/installer/key/audio" "$K/install/audio"

echo "[3/4] Recovery (BaseSystem)"
mkdir -p "$K/com.apple.recovery.boot"
cp "$SRC/BaseSystem.dmg" "$SRC/BaseSystem.chunklist" "$K/com.apple.recovery.boot/"

echo "[4/4] InstallESD em partes de 1,5 GB (limite FAT32) - ~10 min"
stat -c %s "$SRC/InstallESD.dmg" > "$K/install/InstallESD.size"
split -b 1500m "$SRC/InstallESD.dmg" "$K/install/InstallESD.part_"
sync
echo; echo "Pendrive pronto. Próximo passo: docs/primeiro-boot.md"
