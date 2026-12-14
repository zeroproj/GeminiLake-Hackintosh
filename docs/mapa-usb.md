# Mapa USB (sessão 2, medido no Linux)

xHCI `8086:31a8` (`\_SB.PCI0.XHC`). Notebook tem **duas** portas USB-A.

| Porta macOS | nº | Uso visto no Linux | UsbConnector |
|---|---|---|---|
| HS02 | 2 | Porta física A (receptor Logitech) | 3 |
| SS05 | 14 | Par USB 3 da HS02 (sysfs `peer`) | 3 |
| HS06 | 6 | Porta física B (pendrive GLKMOJAVE) | 3 |
| HS01 / SS01 | 1 / 10 | Mesma localização ACPI da HS06 (location 0x80000001); possível par da porta B | 3 |
| HS07 | 7 | Câmera `0c45:6321` (interna) | 255 |
| HS08 | 8 | Leitor SD Genesys `05e3:0761` (interno) | 255 |
| HS09 | 9 | Bluetooth `8087:0aaa` (interno) | 255 |
| HS03, HS04, HS05, SS02 | 3,4,5,11 | Nada visto; mantidas por precaução | 255 |

12 portas (limite 15), `XhciPortLimit` desligado. Kext gerada por `scripts/build-efi.py` (`UTBMap.kext`, USBToolBox).
A confirmar no macOS: quais portas a porta B usa em USB 3 (testar com um dispositivo USB 3) e depois remover as não usadas.
Teste sem o mapa: boot-arg `-utbmapoff`.

Carregador/bateria (Linux): `ADP1` online 1→0 ao desconectar, `BAT0` Charging→Discharging. Eventos ACPI funcionam.
