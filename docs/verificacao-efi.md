# Verificação dos componentes da EFI (sessão 2, 2026-12-14)

Base: `upstream/mojave-unowhy-y13` @ 011e6cd. Releases oficiais baixadas do GitHub em
`upstream/kexts-oficiais/` (fora do git). Comparação com `diff -r` do bundle inteiro (binário + Info.plist + PlugIns).

## OpenCore 1.0.8
- Zips oficiais conferidos: DEBUG `3f5f42b8…`, RELEASE `2011e8b7…` (ver `upstream/VERSIONS.txt`).
- **Correção da sessão 1:** a EFI do Y13 é mista. `OpenCanopy.efi` e `ResetNvramEntry.efi` são as **RELEASE**
  oficiais; `BOOTx64.efi`, `OpenCore.efi`, `OpenRuntime.efi`, `OpenHfsPlus.efi`, `OpenPartitionDxe.efi` e
  `OpenShell.efi` são DEBUG. Todos são oficiais.
- Desde a sessão 2, `build-efi.py` copia **todos** os `.efi` do pacote oficial do perfil
  (debug → DEBUG, release → RELEASE) e recusa a combinação errada.

## Kexts
| Kext | Resultado |
|---|---|
| AppleALC 1.9.8 | idêntico ao oficial RELEASE |
| ECEnabler 1.0.6 | idêntico ao oficial RELEASE (repo atual: averycblack/ECEnabler) |
| EmeraldSDHC 0.1.2 | idêntico ao oficial RELEASE |
| IntelBluetoothFirmware / Injector 2.4.0 | idênticos ao oficial |
| Lilu 1.7.2 | idêntico ao oficial RELEASE |
| RestrictEvents 1.1.6 | idêntico ao oficial RELEASE |
| VirtualSMC / SMCBatteryManager 1.3.8 | idênticos ao oficial RELEASE |
| WhateverGreen 1.7.1 | idêntico ao oficial RELEASE |
| VoodooPS2Controller 2.3.7 | idêntico ao oficial RELEASE |
| USBToolBox 1.2.0 | idêntico ao oficial **DEBUG** |
| VoodooI2CHID 2.9.1 | idêntico ao oficial **DEBUG** |
| GLKFBPatch 2.3.3 | idêntico à release oficial (sessão 1) |
| AirportItlwm 2.3.0 Mojave | binário = oficial + `tools/patch-airportitlwm-1014.py` (reproduzido byte a byte). Info.plist difere em **uma** chave: `IOProbeScore` 2000 → 3000 (não documentado no Y13) |
| glk/VoodooI2C 2.9.1 | VoodooI2C e demais plugins idênticos ao RELEASE; **VoodooGPIO.kext modificado** (ver abaixo) |
| GLKHdaMatch, VoodooI2CGLK, IntelBluetoothInjector | só Info.plist (sem binário) |

### VoodooGPIO modificado (glk/VoodooI2C.kext)
- Adiciona a classe `VoodooGPIOGeminiLake` (match `INT3453` com `_UID 4`). Compilado com SDK macOS 27.2.
- **Fonte não publicada** no repositório do Y13 nem no GLKFBPatch → status: binário de terceiro não auditável.
- Compatível com esta placa: no nosso DSDT, `INT3453 _UID 4` = `\_SB.GPO3` (SCC), que é exatamente o GPIO
  do `GpioInt` do touchpad `TPD1` (GPO3, pino 1).

## Patches de kernel "crumb" (desmontados com objdump)
Valem só para o kernel 18A391 (offsets/Find exatos).

- **crumb cave** (sobrescreve o início de `_dtrace_probe`): código auxiliar.
  - `+0x00` espera o buffer de entrada do i8042 esvaziar (porta 0x64 bit 1); `+0x10` espera/lê a porta 0x60;
  - `+0x23` envia comando de LEDs do teclado (0xED + máscara em BL); `+0x40` laço de atraso;
  - `+0x4E` pisca o LED Caps Lock (liga, espera, desliga, espera) — "migalha" de depuração visual;
  - `+0x7F` **null-guard**: lê um ponteiro de função global (RIP-relativo); se não nulo, `jmp` para ele; senão `ret`.
- **crumb nullguard_interrupt** (em `_interrupt`): troca `call *[rip+X]` (chamada indireta, 6 bytes) por
  `call cave+0x7F; nop`. Verificado aritmeticamente: o global lido pela cave é **o mesmo** endereço da chamada
  original (A+0x949AEB nos dois casos). Efeito: uma interrupção que chegue antes de o handler ser registrado
  deixa de causar panic (chamada a ponteiro nulo).
- **Conclusão:** a hipótese da sessão 1 ("polling da porta 0x64 a partir de `_interrupt`") estava **errada**.
  `_interrupt` só usa o null-guard; as rotinas i8042/LED (`+0x00..+0x4E`) **não são chamadas por nenhum patch
  ativo** (resto de depuração). Efeito colateral: `_dtrace_probe` fica inutilizado (DTrace não funciona).
  Decisão: **manter os dois patches** (o null-guard é provavelmente necessário no Gemini Lake).
- Os patches `skip _xcpm_*` desativam o XCPM (Goldmont Plus não é suportado por ele).

### Sessão 4 — os patches crumb NÃO casam com o kernel instalado
- Kernel do Mojave instalado (`/System/Library/Kernels/kernel`, 18A391, SHA256 `8fad77c4…d6f57f`):
  - `_dtrace_probe` (0xffffff800035ae10): os primeiros 38 bytes batem com o Find da "cave"; depois o `call` relativo
    difere (`e8 56791700` aqui × `e8 b6891700` no Find).
  - `_interrupt` (0xffffff80004d7c00): a chamada indireta está em `+0x146`: `ff15 4c7e9400 658b0425…`;
    o Find espera `ff15 e59a9400`. O kernel do qual o Y13 tirou os patches tinha outro layout.
- Resultado: OpenCore loga "Not Found" em todos os boots; os patches nunca rodaram aqui e o sistema funciona sem eles.
- Decisão: desligados no `build-efi.py` (sem mudança de comportamento). Se aparecer panic de chamada nula em
  `_interrupt`, portar: Find = `ff154c7e9400658b04251800000039d80f85` (Base `_interrupt`), recalcular o rel32 do
  `call cave+0x7F` e o RIP-relativo do global dentro da cave para este kernel.
