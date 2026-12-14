#!/bin/bash
# Pós-instalação 1 — roda NO MOJAVE do notebook, como root, com o pendrive GLKMOJAVE montado:
#   sudo bash /Volumes/GLKMOJAVE/GeminiLake-Hackintosh/scripts/mojave-pos-instalacao.sh
#
# 1. Desliga o daemon de áudio herdado do Y13 (org.y13.audio): ele descarrega/recarrega o AppleHDA e,
#    nas duas vezes registradas (sessão 4), um panic "freed zone element modified" veio 6-11 s depois.
# 2. Copia o config.plist do pendrive (AppleALC/GLKHdaMatch e SSDT-PNLF desligados) para a EFI do eMMC,
#    com backup do anterior. Assim o notebook passa a iniciar sem o pendrive.
# 3. Coleta diagnóstico (sem seriais/MACs) em logs/mojave-<data>/ no pendrive.
# Compatível com o bash 3.2 do Mojave.
set -u
[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
PEN=/Volumes/GLKMOJAVE
[ -f "$PEN/EFI/OC/config.plist" ] || { echo "Pendrive GLKMOJAVE não encontrado em $PEN"; exit 1; }
case "$(sw_vers -productVersion)" in 10.14*) ;; *) echo "Isto é para o Mojave do notebook; aqui é $(sw_vers -productVersion)."; exit 1;; esac
OUT="$PEN/GeminiLake-Hackintosh/logs/mojave-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
LOG="$OUT/pos-instalacao.log"
say() { echo "$*" | tee -a "$LOG"; }
# remove seriais, UUIDs de hardware e MACs do que for salvo
san() { sed -E -e 's/([Ss]erial [Nn]umber[^:]*: ).*/\1<removido>/' -e 's/(Hardware UUID: ).*/\1<removido>/' \
  -e 's/(Provisioning UDID: ).*/\1<removido>/' -e 's/([0-9a-fA-F]{2}[:-]){5}[0-9a-fA-F]{2}/<mac>/g' \
  -e 's/("IOPlatformSerialNumber" = ).*/\1<removido>/' -e 's/("IOPlatformUUID" = ).*/\1<removido>/'; }

say "=== pós-instalação 1 — $(date)"
say "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"

# ---- 1. daemon de áudio ----------------------------------------------------------------------
say "[1/3] daemon de áudio org.y13.audio"
P=/Library/LaunchDaemons/org.y13.audio.plist
if [ -f "$P" ]; then
  launchctl unload "$P" 2>/dev/null
  mkdir -p /Library/Y13/desativado && mv "$P" /Library/Y13/desativado/ \
    && say "   desligado (plist guardado em /Library/Y13/desativado/)" || say "   ERRO ao mover $P"
else
  say "   já não está instalado"
fi
[ -f /Library/Y13/audio.log ] && cp /Library/Y13/audio.log "$OUT/audio.log"

# ---- 2. EFI do eMMC ---------------------------------------------------------------------------
say "[2/3] config.plist da EFI interna"
ESP=""
for d in $(diskutil list internal physical | awk '/^\/dev\//{print $1}'); do
  p=$(diskutil list "$d" | awk '$2=="EFI"{print $NF; exit}')
  [ -n "$p" ] && { ESP="/dev/$p"; break; }
done
if [ -z "$ESP" ]; then
  say "   ERRO: partição EFI interna não encontrada; nada alterado na EFI"
else
  diskutil mount "$ESP" >/dev/null 2>&1
  M=$(diskutil info "$ESP" | awk -F': *' '/Mount Point/{print $2}')
  if [ -n "$M" ] && [ -f "$M/EFI/OC/config.plist" ]; then
    B="$M/EFI/OC/config.plist.antes-sessao4"
    [ -f "$B" ] || cp "$M/EFI/OC/config.plist" "$B"
    cp "$M/EFI/OC/config.plist" "$OUT/config-emmc-antes.plist"
    cp "$PEN/EFI/OC/config.plist" "$M/EFI/OC/config.plist" && plutil -lint "$M/EFI/OC/config.plist" | tee -a "$LOG"
    if cmp -s "$PEN/EFI/OC/config.plist" "$M/EFI/OC/config.plist"; then
      say "   $ESP: config.plist do pendrive copiado (backup: EFI/OC/config.plist.antes-sessao4)"
    else
      say "   ERRO: cópia não confere"
    fi
    find "$M/EFI" -name '._*' -delete 2>/dev/null
  else
    say "   ERRO: $ESP sem EFI/OC/config.plist (montado em '$M'); nada alterado"
  fi
  diskutil unmount "$ESP" >/dev/null 2>&1
fi

# ---- 3. diagnóstico ---------------------------------------------------------------------------
say "[3/3] coletando diagnóstico em $OUT"
{
  uname -a; echo; nvram boot-args 2>&1; echo; diskutil list
} > "$OUT/sistema.txt" 2>&1
kextstat 2>/dev/null | grep -v com.apple > "$OUT/kexts-terceiros.txt"
kextstat 2>/dev/null | grep -iE "HDA|Graphics|Framebuffer|AppleIntel|USB|SDHC|Emerald|Battery|SMC" > "$OUT/kexts-relevantes.txt"
for t in SPDisplaysDataType SPAudioDataType SPAirPortDataType SPBluetoothDataType SPUSBDataType SPPowerDataType \
         SPStorageDataType SPNVMeDataType SPSerialATADataType SPCardReaderDataType SPMemoryDataType; do
  system_profiler "$t" 2>/dev/null | san > "$OUT/$t.txt"
done
system_profiler SPHardwareDataType 2>/dev/null | san > "$OUT/SPHardwareDataType.txt"
pmset -g > "$OUT/pmset.txt" 2>&1; pmset -g batt >> "$OUT/pmset.txt" 2>&1; pmset -g assertions >> "$OUT/pmset.txt" 2>&1
ioreg -l -w0 -r -c AppleSmartBattery 2>/dev/null | san > "$OUT/ioreg-bateria.txt"
ioreg -l -w0 -r -c AppleIntelFramebuffer 2>/dev/null | san | head -400 > "$OUT/ioreg-framebuffer.txt"
ioreg -l -w0 -p IODeviceTree -n PNLF 2>/dev/null | head -50 > "$OUT/ioreg-pnlf.txt"
ioreg -w0 -c IOPCIDevice 2>/dev/null > "$OUT/ioreg-pci.txt"
ifconfig -a 2>/dev/null | grep -E "^[a-z]|status|inet " | san > "$OUT/rede.txt"
cp /Library/Y13/firstboot.log "$OUT/" 2>/dev/null
ls -la /Library/Logs/DiagnosticReports/ > "$OUT/diagnosticreports.txt" 2>&1
cp /Library/Logs/DiagnosticReports/*.panic "$OUT/" 2>/dev/null
log show --last boot --style syslog --predicate 'sender == "kernel"' 2>/dev/null \
  | grep -iE "error|fail|panic|GLK|EmeraldSDHC|SDHC|VoodooI2C|Voodoo|AirportItlwm|itlwm|Bluetooth|SMCBattery|ECEnabler|UTB|USBToolBox|Backlight|PNLF|AppleHDA|AppleALC" \
  | san | tail -3000 > "$OUT/kernel-log-filtrado.txt"
sync
say "Pronto. Arquivos em: $OUT"
say "Agora: ejete o pendrive, reinicie SEM ele e veja se o notebook inicia sozinho pelo eMMC."
