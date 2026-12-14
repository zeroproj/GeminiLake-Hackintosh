#!/bin/sh
# Runs once, as root, at the first start of the installed Mojave (LaunchDaemon org.y13.firstboot).
# Log: /Library/Y13/firstboot.log
L=/Library/Y13/firstboot.log
exec >> "$L" 2>&1
echo "=== $(date)"
# Sleep does not wake on the Y13 yet: no hibernation, no standby.
pmset -a hibernatemode 0 standby 0 autopoweroff 0; rm -f /private/var/vm/sleepimage
# dyld shared cache, if the installer could not build it from Recovery.
if [ ! -f /private/var/db/dyld/dyld_shared_cache_x86_64 ]; then update_dyld_shared_cache -force; echo "dyld cache: $?"; fi
# Leftovers of the installation: say what is there and how big, then remove it, then say what is left.
for d in "/macOS Install Data" /.y13; do
  if [ -e "$d" ]; then echo "removing $d ($(du -sh "$d" 2>/dev/null | awk '{print $1}'))"; ls -A "$d" | head -20; else echo "absent: $d"; fi
done
rm -rf "/macOS Install Data" /.y13
echo "after clean-up: $(ls -d "/macOS Install Data" /.y13 2>&1 | tr '\n' ' ')"
echo "boot.efi: $(ls -l /System/Library/CoreServices/boot.efi 2>&1)"; echo "bless: $(bless --getBoot 2>&1)"
# Done: remove ourselves. Apagar o plist ANTES do unload: o unload encerra este próprio script
# (no Y13 original o rm nunca rodava e o first-boot repetia a cada boot — visto na sessão 4).
rm -f /Library/LaunchDaemons/org.y13.firstboot.plist
echo "first boot done"
launchctl remove org.y13.firstboot 2>/dev/null
