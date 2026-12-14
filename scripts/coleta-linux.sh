#!/bin/bash
# Coleta TUDO do hardware no Linux antes de apagar o eMMC (sessão 2). Rodar no notebook N4020:
#     sudo bash scripts/coleta-linux.sh
# Saída: hardware/coleta-linux/ (no projeto). Seriais, UUIDs e MACs são removidos.
# Somente leitura: não altera nada no sistema.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
O="$ROOT/hardware/coleta-linux"; mkdir -p "$O"/{bin,edid,sysfs}
[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
san() { sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/XX:XX:XX:XX:XX:XX/g; s/((Serial Number|UUID|Asset Tag|iSerial|serial)[^:]*:[[:space:]]*).*/\1<removido>/I'; }
run() { local f=$1; shift; echo "== $*" > "$O/$f"; "$@" 2>&1 | san >> "$O/$f"; }
dump() { for x in "$@"; do [ -e "$x" ] && { echo "== $x"; cat "$x" 2>&1; }; done; }
echo "[1/9] PCI/USB/DMI"
run lspci-vvv.txt lspci -nnvvv
run lspci-xxxx.txt lspci -nn -xxxx
run lsusb-v.txt lsusb -v
run lsusb-t.txt lsusb -tv
run dmidecode.txt dmidecode
run lshw.txt lshw -sanitize
for p in /sys/bus/usb/devices/usb*/*-0:1.0/usb*-port*; do
  echo "$(basename "$p") connect_type=$(cat "$p/connect_type" 2>/dev/null) location=$(cat "$p/location" 2>/dev/null) peer=$(basename "$(readlink "$p/peer" 2>/dev/null)" 2>/dev/null)"
done > "$O/usb-portas-sysfs.txt"

echo "[2/9] CPU / energia / térmico"
dump /proc/cpuinfo > "$O/cpuinfo.txt"
{ for f in /sys/devices/system/cpu/cpu0/cpufreq/*; do echo "$(basename "$f"): $(cat "$f" 2>/dev/null)"; done
  for s in /sys/devices/system/cpu/cpu0/cpuidle/state*; do echo "$(basename "$s") $(cat "$s/name") lat=$(cat "$s/latency") res=$(cat "$s/residency")"; done
  for z in /sys/class/thermal/thermal_zone*; do echo "$(basename "$z") $(cat "$z/type") $(cat "$z/temp")"; done
  for d in /sys/class/power_supply/*; do echo "== $d"; cat "$d/uevent"; done
} > "$O/cpu-energia.txt" 2>&1
modprobe msr 2>/dev/null
command -v rdmsr >/dev/null && for m in 0xce 0x198 0x199 0x1a0 0xe2 0x1ad 0x606 0x610; do echo "$m $(rdmsr -p0 $m 2>&1)"; done > "$O/msr.txt"

echo "[3/9] Vídeo (EDID, VBT, i915)"
for e in /sys/class/drm/card*-*/edid; do n=$(basename "$(dirname "$e")"); cat "$e" > "$O/edid/$n.bin"; [ -s "$O/edid/$n.bin" ] || rm -f "$O/edid/$n.bin"; done  # sysfs informa tamanho 0
D=/sys/kernel/debug/dri; mount -t debugfs none /sys/kernel/debug 2>/dev/null
for f in "$D"/*/i915_vbt; do [ -e "$f" ] && cp "$f" "$O/bin/i915_vbt.bin"; done
for f in i915_display_info i915_capabilities i915_frequency_info i915_gpu_info i915_dmc_info; do
  for x in "$D"/*/$f; do [ -e "$x" ] && cat "$x" > "$O/$f.txt" 2>&1; done; done
{ for b in /sys/class/backlight/*; do echo "== $b type=$(cat "$b/type") max=$(cat "$b/max_brightness") atual=$(cat "$b/brightness")"; done
  for c in /sys/class/drm/card*-*; do echo "$(basename "$c") $(cat "$c/status") $(tr '\n' ' ' < "$c/modes" 2>/dev/null)"; done
} > "$O/video.txt"

echo "[4/9] Áudio"
for c in /proc/asound/card*/codec*; do echo "=== $c"; cat "$c"; done > "$O/hda-codecs-full.txt"
for h in /sys/class/sound/hwC*; do for f in vendor_id subsystem_id revision_id init_pin_configs driver_pin_configs user_pin_configs; do
  echo "== $h/$f"; cat "$h/$f" 2>/dev/null; done; done > "$O/hda-pins.txt"
cat /proc/asound/cards > "$O/asound-cards.txt"

echo "[5/9] Entrada (teclado, touchpad, I2C, GPIO)"
cat /proc/bus/input/devices > "$O/input-devices.txt"
{ for d in /sys/bus/i2c/devices/*; do echo "$(basename "$d") $(cat "$d/name" 2>/dev/null) $(readlink -f "$d/firmware_node" 2>/dev/null)"; done; } > "$O/i2c.txt"
for h in /sys/bus/hid/devices/*; do [ -e "$h/report_descriptor" ] && cp "$h/report_descriptor" "$O/bin/hid-$(basename "$h").rdesc"; done
ls /sys/bus/hid/devices/ > "$O/hid-devices.txt"
for p in /sys/kernel/debug/pinctrl/*; do [ -d "$p" ] && { echo "=== $p"; cat "$p/pins" "$p/pinmux-pins" 2>/dev/null; }; done > "$O/pinctrl.txt"
cat /sys/kernel/debug/gpio > "$O/gpio.txt" 2>&1

echo "[6/9] ACPI / firmware / interrupções"
ls -l /sys/firmware/acpi/tables /sys/firmware/acpi/tables/dynamic > "$O/acpi-tabelas.txt" 2>&1
grep . /sys/firmware/acpi/interrupts/* > "$O/acpi-interrupts.txt" 2>/dev/null
cat /proc/interrupts > "$O/interrupts.txt"; cat /proc/iomem > "$O/iomem.txt"; cat /proc/ioports > "$O/ioports.txt"
cat /sys/power/mem_sleep /sys/power/state > "$O/sono.txt" 2>&1
run efibootmgr.txt efibootmgr -v
ls /sys/firmware/efi/efivars | sed -E 's/-[0-9a-f-]{36}$//' | sort -u > "$O/efivars-nomes.txt"
dmesg | san > "$O/dmesg.txt"

echo "[7/9] Rede e Bluetooth"
run iw-list.txt iw list
run ip-link.txt ip -d link
dmesg | grep -iE 'iwlwifi|bluetooth|btintel' | san > "$O/wifi-bt-dmesg.txt"

echo "[8/9] Armazenamento (eMMC, SD)"
run lsblk.txt lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,TRAN,ROTA,PHY-SEC,LOG-SEC
for m in /sys/class/mmc_host/mmc*/mmc*; do [ -d "$m" ] && for f in name type manfid oemid date rev hwrev fwrev csd ext_csd preferred_erase_size; do echo "$f: $(cat "$m/$f" 2>/dev/null)"; done; done > "$O/emmc.txt"
for f in /sys/kernel/debug/mmc*/ios /sys/kernel/debug/mmc*/*/ext_csd; do [ -e "$f" ] && { echo "== $f"; cat "$f"; }; done >> "$O/emmc.txt" 2>/dev/null

echo "[9/9] Teclas Fn (interativo, 90 s)"
KBD=$(awk '/AT Translated Set 2 keyboard/{f=1} f&&/Handlers/{print $0; exit}' /proc/bus/input/devices | grep -o 'event[0-9]*')
if command -v evtest >/dev/null && [ -n "$KBD" ]; then
  echo ">>> Pressione AGORA, em ordem, cada tecla Fn uma vez (Fn+F1, Fn+F2 ... Fn+F12), devagar. 90 segundos."
  timeout 90 evtest "/dev/input/$KBD" > "$O/teclas-fn-evtest.txt" 2>&1
else
  echo "    (evtest não instalado: 'sudo apt install evtest' e rode de novo, ou pule)"; fi
dmesg | grep -i 'atkbd\|unknown key' > "$O/teclas-atkbd.txt"

chown -R "${SUDO_UID:-0}:${SUDO_GID:-0}" "$O" 2>/dev/null
echo "Pronto: $(find "$O" -type f | wc -l) arquivos em $O"
