#!/bin/bash
# Etapa 2 do pendrive: acrescenta Recovery + InstallESD a um pendrive GLKMOJAVE já preparado (não apaga nada).
#     sudo bash scripts/add-installer-to-key.sh <pasta-18A391> [/dev/sdX1]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:?uso: $0 <pasta-18A391> [/dev/sdX1]}"
PART="${2:-$(blkid -L GLKMOJAVE || true)}"
[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
[ -b "$PART" ] || { echo "Partição GLKMOJAVE não encontrada."; exit 1; }
[ "$(lsblk -no TRAN "/dev/$(lsblk -no PKNAME "$PART")")" = usb ] || { echo "$PART não é USB, recusado."; exit 1; }
(cd "$SRC" && sha256sum -c "$ROOT/installer/mojave-18A391.sha256") || { echo "Não são os arquivos do 18A391."; exit 1; }

M=$(findmnt -rno TARGET -S "$PART" | head -1)
if [ -n "$M" ]; then trap 'sync' EXIT            # já montado (ex.: trabalhando de dentro do pendrive)
else M=$(mktemp -d); mount "$PART" "$M"; trap 'sync; umount "$M"; rmdir "$M"' EXIT; fi
[ -d "$M/EFI/OC" ] && [ -d "$M/install" ] || { echo "Pendrive não foi preparado na etapa 1."; exit 1; }
echo "[1/2] Recovery (BaseSystem)"
mkdir -p "$M/com.apple.recovery.boot"
cp "$SRC/BaseSystem.dmg" "$SRC/BaseSystem.chunklist" "$M/com.apple.recovery.boot/"
echo "[2/2] InstallESD em partes de 1,5 GB (~10 min)"
df -h "$M" | tail -1
rm -f "$M"/install/InstallESD.part_*
stat -c %s "$SRC/InstallESD.dmg" > "$M/install/InstallESD.size"
split -b 1500m "$SRC/InstallESD.dmg" "$M/install/InstallESD.part_"
sync
echo "== verificação"
(cd "$M/com.apple.recovery.boot" && grep -E 'BaseSystem' "$ROOT/installer/mojave-18A391.sha256" | sha256sum -c)
[ "$(cat "$M"/install/InstallESD.part_* | sha256sum | cut -d' ' -f1)" = "$(grep InstallESD "$ROOT/installer/mojave-18A391.sha256" | cut -d' ' -f1)" ] \
  && echo "InstallESD (partes) OK" || { echo "InstallESD nas partes NÃO confere"; exit 1; }
echo "Pendrive completo."
