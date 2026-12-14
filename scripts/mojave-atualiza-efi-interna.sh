#!/bin/bash
# Grava na ESP do eMMC a EFI gerada pelo build-efi.py (EFI/<perfil>/EFI do projeto no pendrive).
# Roda NO MOJAVE, com o pendrive montado:
#   sudo bash /Volumes/GLKMOJAVE/GeminiLake-Hackintosh/scripts/mojave-atualiza-efi-interna.sh [debug|release]
# Antes guarda a EFI atual inteira em /EFI-backup-<data>/ na própria ESP (fora de /EFI, o OpenCore não lê).
# Desfazer: apagar /EFI e renomear o backup para /EFI (ou bootar pelo pendrive).
set -u
[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
P=${1:-debug}; case "$P" in debug|release) ;; *) echo "uso: $0 [debug|release]"; exit 1;; esac
G=/Volumes/GLKMOJAVE/GeminiLake-Hackintosh; SRC="$G/EFI/$P/EFI"
[ -f "$SRC/OC/config.plist" ] && [ -f "$SRC/OC/OpenCore.efi" ] || { echo "Sem EFI gerada em $SRC (pendrive montado?)"; exit 1; }

ESP=""
for d in $(diskutil list internal physical | awk '/^\/dev\//{print $1}'); do
  p=$(diskutil list "$d" | awk '$2=="EFI"{print $NF; exit}'); [ -n "$p" ] && { ESP="/dev/$p"; break; }
done
[ -n "$ESP" ] || { echo "ESP interna não encontrada"; exit 1; }
diskutil mount "$ESP" >/dev/null
M=$(diskutil info "$ESP" | awk -F': *' '/Mount Point/{print $2}')
[ -d "$M/EFI/OC" ] || { echo "ESP $ESP sem EFI/OC (montada em '$M')"; exit 1; }

# A EFI gerada tem SMBIOS (do backups/smbios.local.plist); conferir que é o MESMO SMBIOS da ESP atual,
# senão o macOS veria outra máquina (iCloud/iMessage, licenças).
PB=/usr/libexec/PlistBuddy
for k in SystemSerialNumber MLB SystemUUID; do
  a=$($PB -c "Print :PlatformInfo:Generic:$k" "$M/EFI/OC/config.plist" 2>/dev/null)
  b=$($PB -c "Print :PlatformInfo:Generic:$k" "$SRC/OC/config.plist" 2>/dev/null)
  [ "$a" = "$b" ] || { echo "ERRO: SMBIOS ($k) da EFI gerada difere do atual; nada alterado"; diskutil unmount "$ESP" >/dev/null; exit 1; }
done

BK="$M/EFI-backup-$(date +%Y%m%d-%H%M%S)"
cp -R "$M/EFI" "$BK" && echo "backup: $BK"
rsync -rt --delete "$SRC/" "$M/EFI/" || { echo "ERRO no rsync; restaure de $BK"; exit 1; }
find "$M/EFI" -name '._*' -delete 2>/dev/null
plutil -lint "$M/EFI/OC/config.plist"
"$G/upstream/OpenCore-1.0.8/DEBUG/Utilities/ocvalidate/ocvalidate" "$M/EFI/OC/config.plist" | tail -1
diff -rq "$SRC" "$M/EFI" && echo "ESP interna = EFI $P do projeto"
ls "$M"
diskutil unmount "$ESP" >/dev/null
sync
