#!/bin/bash
# Liga/desliga, na EFI do eMMC, as versões DEBUG oficiais de Lilu 1.7.2 + VirtualSMC/SMCBatteryManager 1.3.8
# e os boot-args -vsmcdbg -liludbgall (log detalhado da bateria). Roda NO MOJAVE, com o pendrive montado:
#   sudo bash /Volumes/GLKMOJAVE/GeminiLake-Hackintosh/scripts/efi-bateria-debug.sh on|off
# "on" guarda antes os kexts RELEASE e o config.plist em EFI/backup-bateria-release/ (na própria ESP).
# "off" restaura esse backup. Depois de qualquer um dos dois: reiniciar.
set -u
[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
MODE=${1:-}; case "$MODE" in on|off) ;; *) echo "uso: $0 on|off"; exit 1;; esac
G=/Volumes/GLKMOJAVE/GeminiLake-Hackintosh; X="$G/upstream/kexts-oficiais/x"
KEXTS="Lilu VirtualSMC SMCBatteryManager"
src() { case "$1" in Lilu) echo "$X/Lilu-1.7.2-DEBUG/Lilu.kext";; *) echo "$X/VirtualSMC-1.3.8-DEBUG/Kexts/$1.kext";; esac; }
for k in $KEXTS; do [ -d "$(src $k)" ] || { echo "Falta $(src $k) (pendrive montado?)"; exit 1; }; done

ESP=""
for d in $(diskutil list internal physical | awk '/^\/dev\//{print $1}'); do
  p=$(diskutil list "$d" | awk '$2=="EFI"{print $NF; exit}'); [ -n "$p" ] && { ESP="/dev/$p"; break; }
done
[ -n "$ESP" ] || { echo "ESP interna não encontrada"; exit 1; }
diskutil mount "$ESP" >/dev/null
M=$(diskutil info "$ESP" | awk -F': *' '/Mount Point/{print $2}')
OC="$M/EFI/OC"; B="$M/EFI/backup-bateria-release"
[ -f "$OC/config.plist" ] || { echo "Sem $OC/config.plist"; exit 1; }
PB=/usr/libexec/PlistBuddy; BA=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args"

if [ "$MODE" = on ]; then
  if [ ! -d "$B" ]; then
    mkdir -p "$B" && cp "$OC/config.plist" "$B/" && for k in $KEXTS; do cp -R "$OC/Kexts/$k.kext" "$B/"; done
    echo "backup RELEASE: $B"
  fi
  for k in $KEXTS; do rm -rf "$OC/Kexts/$k.kext" && cp -R "$(src $k)" "$OC/Kexts/" && echo "DEBUG: $k"; done
  a=$($PB -c "Print $BA" "$OC/config.plist")
  for x in -vsmcdbg -liludbgall; do case " $a " in *" $x "*) ;; *) a="$a $x";; esac; done
  $PB -c "Set $BA $a" "$OC/config.plist"
else
  [ -d "$B" ] || { echo "Sem backup em $B: nada a restaurar"; exit 1; }
  for k in $KEXTS; do rm -rf "$OC/Kexts/$k.kext" && cp -R "$B/$k.kext" "$OC/Kexts/" && echo "RELEASE: $k"; done
  cp "$B/config.plist" "$OC/config.plist" && rm -rf "$B" && echo "config.plist restaurado; backup removido"
fi
find "$M/EFI" -name '._*' -delete 2>/dev/null
plutil -lint "$OC/config.plist"
"$G/upstream/OpenCore-1.0.8/DEBUG/Utilities/ocvalidate/ocvalidate" "$OC/config.plist" | tail -1
echo "boot-args: $($PB -c "Print $BA" "$OC/config.plist")"
for k in $KEXTS; do
  if diff -rq "$(src $k)" "$OC/Kexts/$k.kext" >/dev/null; then echo "$k: DEBUG oficial"; else echo "$k: não é o DEBUG (RELEASE)"; fi
done
diskutil unmount "$ESP" >/dev/null
sync
