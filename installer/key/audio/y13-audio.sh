#!/bin/sh
# Y13 audio, second half (the first half is EFI/OC/Kexts/GLKHdaMatch.kext). Runs as root at every start.
# AppleALC applies its codec layout only after it sees AppleHDA load a SECOND time: on this machine IOHDAFamily
# and AppleHDAController are loaded before Lilu can watch them, so AppleHDA is unloaded and loaded once more.
# Log: /Library/Y13/audio.log
L=/Library/Y13/audio.log
exec >> "$L" 2>&1
echo "=== $(date)"
i=0; while [ $i -lt 120 ]; do kextstat -l | grep -q "com.apple.driver.AppleHDA " && break; i=$((i+1)); sleep 1; done
kextstat -l | grep -q "com.apple.driver.AppleHDA " || { echo "AppleHDA never loaded: no HDA controller attached (see the EFI side)"; exit 0; }
sleep 5
n=0
while [ $n -lt 3 ]; do
  kextunload -b com.apple.driver.AppleHDAHardwareConfigDriver >/dev/null 2>&1
  if kextunload -b com.apple.driver.AppleHDA && kextload /System/Library/Extensions/AppleHDA.kext; then echo "AppleHDA reloaded"; break; fi
  n=$((n+1)); sleep 5
done
sleep 5
echo "output: $(osascript -e 'output volume of (get volume settings)' 2>&1)"
