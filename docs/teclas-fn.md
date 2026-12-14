# Teclas Fn (sessão 2, capturadas no Linux com evtest; bruto em hardware/coleta-linux/teclas-fn-evtest.txt)

## Pelo teclado PS/2 (scancodes set 1; "e0 xx" aparece no Linux como 0x80|xx)
| Linux | Scancode | macOS (VoodooPS2) |
|---|---|---|
| KEY_HOMEPAGE | e0 32 | mapear se útil |
| Ctrl+Win+F24 (KEY_ZENKAKUHANKAKU 0x76) | 1d + e0 5b + 76 | atalho de **liga/desliga touchpad** do Windows → mapear p/ VoodooI2C/PS2 |
| KEY_VOLUMEDOWN / UP / MUTE | e0 2e / e0 30 / e0 20 | padrão do VoodooPS2 (deve funcionar) |
| KEY_PLAYPAUSE / PREVIOUS / NEXT | e0 22 / e0 10 / e0 19 | padrão do VoodooPS2 |
| KEY_PAUSE, KEY_INSERT, KEY_SYSRQ (PrtSc), KEY_NUMLOCK | e1 1d 45 / e0 52 / e0 37 / 45 | padrão |
| KEY_102ND (tecla \| ISO) | 56 | padrão (layout ABNT/ISO) |

## Pelo EC/ACPI (não passam pelo teclado → não aparecem no evtest)
DSDT `\_SB.PCI0.SBRG.H_EC`: `_Q06` → `HIDD.HPEM(0x14)` e `_Q07` → `HIDD.HPEM(0x13)` (Intel HID, INT33D5):
códigos 0x13/0x14 = **brilho −/+** no driver intel-hid do Linux. `_Q80/_Q81` → Notify(HIDD, 0xC4..0xC7) (volume via HID).
macOS não tem driver Intel HID: fazer SSDT que renomeia `_Q06/_Q07` e notifica `PS2K` (0x0205/0x0206 no VoodooPS2),
ou BrightnessKeys.kext com Notify no `GFX0`. A fazer no macOS.
