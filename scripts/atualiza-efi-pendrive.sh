#!/bin/bash
# Atualiza no pendrive GLKMOJAVE (já gravado) só a EFI e os scripts do instalador, sem formatar.
#     bash scripts/atualiza-efi-pendrive.sh [debug|release]     (padrão: debug)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; P=${1:-debug}
SRC="$ROOT/EFI/$P/EFI"; [ -f "$SRC/OC/config.plist" ] || { echo "Gere antes: python3 scripts/build-efi.py $P ..."; exit 1; }
M=$(findmnt -rno TARGET -S LABEL=GLKMOJAVE | head -1); [ -n "$M" ] || { echo "Pendrive GLKMOJAVE não montado."; exit 1; }
rsync -rt --modify-window=2 --delete "$SRC/" "$M/EFI/"
cp "$SRC/OC/config.plist" "$M/install/config-internal.plist"
echo single > "$M/install/mode"
cp "$ROOT"/installer/key/{install.sh,firstboot.sh,org.y13.firstboot.plist} "$M/install/"
sync
diff -r "$SRC" "$M/EFI" && cmp "$ROOT/installer/key/install.sh" "$M/install/install.sh" && echo "Pendrive atualizado: EFI $P + instalador (eMMC interno)."
