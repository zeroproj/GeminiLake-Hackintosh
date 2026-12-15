# PROJECT_STATE — GeminiLake-Hackintosh

Última atualização: 2026-12-14 (sessão 4)

## Estratégia (decidida pelo usuário)
1. Montar a **EFI base** a partir do que já funciona: EFI do Unowhy Y13 + GLKFBPatch 2.3.3.
2. Só depois desenvolver o que falta (suspensão, mapa USB, eMMC, etc.).

## Hardware (validado no Linux, ver `hardware/`)
| Item | Valor |
|---|---|
| Modelo | NHJ-W11H-CE2, placa "Notebook HQ" (subsystem IP3 Tech 1e50) |
| BIOS | AMI GN15V103 (12/06/2023), UEFI x64, Secure Boot **desligado** |
| CPU | Celeron N4020, fam 6 / modelo 0x7A / stepping 8, µcode 0x26. Sem AVX/BMI1/BMI2. Tem SSE4.2, SHA, MOVBE |
| GPU | UHD 600 `8086:3185` (mesmo ID do Y13). eDP 1366x768, `intel_backlight` |
| RAM | 4 GB (3,6 GiB visíveis) |
| eMMC | `8086:31cc` (sdhci-pci), 115 GB — Linux Mint 22.1 (LVM) |
| Leitor SD | `8086:31d0` + leitor USB Genesys `05e3:0761` (`sda` 0 B = sem cartão) |
| SATA | AHCI `8086:31e3` ativo, nenhum disco → verificar se existe slot M.2 SATA |
| Wi-Fi / BT | Intel AC 9560 CNVi `8086:31dc` / BT `8087:0aaa` |
| Áudio | HDA `8086:3198`, codec **Realtek ALC269VC** (sub 10ec:111e) + HDMI GLK |
| Teclado | PS/2 (i8042) |
| Touchpad | `HTIX5288` (_CID PNP0C50), `\_SB.PCI0.I2C7.TPD1`, addr 0x2C, GpioInt GPO3 pino 1 (I2C7 = `8086:31ba`) |
| Bateria | `\_SB.PCI0.SBRG.H_EC.BAT0`, 4000 mAh, 7,7 V, já reporta em mAh |
| Sono | `_S0 _S3 _S4 _S5` presentes; Linux: mem_sleep `[deep]` (suspensão no Linux ainda **não testada**) |

## Comparação com o Unowhy Y13
Mesmos caminhos ACPI (`PCI0.SBRG.H_EC`, `PCI0.GFX0`, `I2C7.TPD1`, `_SB.CPU0`) → provável mesma família de placa ODM.
Diferenças: Wi-Fi (Y13: 3165), codec (Y13: ALC671), bateria (Y13 reporta em mW → precisava de SSDT-BATT; aqui não), mapa USB, painel.

## Componentes da EFI (verificados)
- OpenCore 1.0.8: `build-efi.py` copia todos os `.efi` do zip oficial do perfil (debug=DEBUG, release=RELEASE).
  (Correção: o Y13 era misto; OpenCanopy/ResetNvramEntry dele são RELEASE.)
- Kexts conferidos byte a byte (sessão 2, `docs/verificacao-efi.md`): todos idênticos aos oficiais, exceto
  AirportItlwm (= oficial + patch 10.14.0 reproduzido; IOProbeScore 2000→3000) e VoodooGPIO dentro de
  glk/VoodooI2C (classe `VoodooGPIOGeminiLake`, sem fonte publicada; casa com GPO3 do touchpad desta placa).

## Alterações em relação ao Y13 (`scripts/build-efi.py`)
- Removidos SSDT-BATT + renames `_BIF/_BST` (firmware já fala mAh).
- Removido UTBDefault (mapa USB do Y13); `XhciPortLimit` mantido.
- `layout-id` 15 → **6** (ALC269-VC). Candidatos seguintes: 7, 8, 66, 24 (via `alcid=`).
- GLKBoot substituído pelo BOOTx64.efi do OpenCore; LauncherOption Disabled.
- Comentário não-ASCII corrigido (ocvalidate).
- Debug: `-v debug=0x100`, Misc.Debug Target=67 (log em arquivo na ESP), picker visível.

## Status por componente
| Componente | Status |
|---|---|
| EFI debug (pendrive e eMMC) | **Validado**: o notebook inicia sozinho pelo eMMC (sessão 4, sem pendrive), estável >6 min, sem panic |
| Gráficos/Metal | **Validado** (sessão 4): 'Intel HD Graphics KBL CRB' 0x87c0, Metal suportado, 1366x768 eDP |
| Brilho (controle no macOS) | **Validado (15/12, ficha 002)**: PNLF + GLKFBPatch com tradução do PWM (rotas em `WriteRegister32`/`hwGetCRTC`, FREQ1 96000 = 200 Hz), sem `-igfxblr`/`max-backlight-freq`. Tecla de brilho funciona do mínimo ao máximo, sem pisca-pisca. (A validação antiga com `-igfxblr` foi desfeita na bisseção da tela preta.) |
| Teclado/Touchpad | **Parcial**: VoodooPS2Keyboard e VoodooI2CHID carregados; usuário usou o assistente inicial. Gestos/teclas Fn não testados |
| Bateria | **Parcial** (SSDT-BATFIX em teste desde 16:32; antes: detecta carregador; sem ele, `pmset` mostra 100% "charged"/"(no estimate)" e **Battery Warning: Final**; capacidade 4000→3920→4000, valores só mudam a cada ~2 min. Amperagem -500 mA OK. Ver `logs/bateria2-*.txt`) |
| Wi-Fi AC9560 / BT | **Wi-Fi validado** (AirportItlwm 2.3.0, conectado, usado para SSH). **BT parcial**: firmware carregado, ligado (0x8087:0x0aaa); pareamento não testado |
| Áudio | **Validado (contorno de tempo)** (sessão 4): AppleALC 1.9.8 + GLKHdaMatch, layout 6, **sem** recarregar o AppleHDA; Lilu/AppleALC DEBUG + `-liludbg -alcdbg` para o Lilu ficar ativo antes do IOHDAFamily. 3 de 3 boots: alto-falante, fone e microfone internos OK. Sem `-liludbg` o layout não é entregue (AppleHDA recebe o padrão de 15073 B) |
| USB | Não testado (sem mapa) |
| eMMC (EmeraldSDHC alpha) | **Parcial**: instalação e boot pelo eMMC funcionam; desempenho/estabilidade não medidos |
| Suspensão | Incompatível no upstream; desenvolvimento futuro (sessão 4: em estudo — GLKFBPatch refaz `initDisplayEngine` KBL no despertar) |
| Apagar só a tela (display sleep) | **Validado** (sessão 4): `pmset displaysleepnow` + acordar → imagem volta normal; registradores (PP, pipe, plano, DDI, backlight) restaurados iguais. `displaysleep 10` configurado |
| Tela preta no boot | **Parcial (15/12)**: com PNLF a tela fica preta até um ciclo de tela (apagar 30 s e acender); o ciclo aos 5 min funcionou, aos 2 min não. Não é o PWM (já certo com a ficha 002), nem gama, nem PSR. Suspeita: estado do painel via AUX/DPCD. Contorno: script automático do ciclo (`org.geminilake.telaboot`) reativado com espera de 240 s de boot — não testado em boot ainda |
| Desligamento lento | **Em investigação**: `shutdown_stall` em quase todo reinício; relatório mostra só processos comuns (imagent, UserEventAgent) |
| Repouso da tela | **Incompatível** (GLKFBPatch: o wake roda `initDisplayEngine`, rejeitado pelo GLK). Contorno: `pmset -a displaysleep 0 sleep 0` aplicado (sessão 4). Fechar a tampa ainda faz dormir |

## Pendências / hipóteses
- Patches "crumb": analisados (sessão 2). `_interrupt` ganha um null-guard da chamada indireta; rotinas i8042/LED
  na cave não são chamadas. Mantidos. DTrace fica inutilizado.
- Instalador: método do Y13 exige **10.14.0 (18A391) completo** (InstallESD + BaseSystem). Fonte oficial ainda não definida.
- `dpkg` do Linux está com configuração interrompida (brave, samba, libgtop) — pré-existente, não mexido. Ferramentas ACPICA usadas a partir do .deb extraído no scratchpad.
- Tabela MSDM (chave Windows) removida do dump por privacidade.

## Como retomar
```bash
cd GeminiLake-Hackintosh
# upstream/ não está no git: re-clonar se faltar (commits em upstream/VERSIONS.txt)
# baixar OpenCore-1.0.8-DEBUG.zip oficial e extrair em <dir>
python3 scripts/build-efi.py debug upstream/OpenCore-1.0.8/DEBUG
python3 scripts/build-efi.py release upstream/OpenCore-1.0.8/RELEASE
```
SMBIOS fica em `backups/smbios.local.plist` (fora do git; não publicar).

## Instalador (decisão do usuário: opção C, 2026-12-14)
- Fonte: archive.org item `macOS_Mojave` → `macOS_Mojave.dmg` (6.045.605.867 B, MD5 456418a8dbe656ec56522dc8e958e237).
  Usuário baixando via torrent (`https://archive.org/download/macOS_Mojave/macOS_Mojave_archive.torrent`) para `installer/download/`.
- Aceite **somente** se `scripts/extract-installer.sh` confirmar SHA256 de InstallESD/BaseSystem/chunklist = 18A391.
- Método de instalação (herdado do Y13): extrai Core.pkg direto no destino, recria receipts/caches/Preboot.
- Adaptações nossas (`installer/key/install.sh`, `scripts/make-key-linux.sh`): alvo = SSD externo USB escolhido
  pelo usuário, disco interno recusado; OpenCore na ESP do SSD; sem `bless --setBoot`; sem teclas F do Y13.

## Mudança de plano (sessão 2, decisão do usuário)
- Instalar em **single boot no eMMC interno** (Linux Mint será apagado). `install.sh` detecta o eMMC (Y13 single).
- Antes: `sudo bash scripts/coleta-linux.sh` (coleta completa → `hardware/coleta-linux/`), depois trabalho só no macOS.
- Mapa USB próprio (`UTBMap.kext`, 12 portas, `docs/mapa-usb.md`), `XhciPortLimit` desligado.
- Carregador/bateria: eventos ACPI ADP1/BAT0 validados no Linux.
- Pendrive precisa de `bash scripts/atualiza-efi-pendrive.sh` (EFI com mapa USB + install.sh do eMMC).

## Sessão 3 (2026-12-14) — pisca-pisca do brilho no instalador
- Recovery inicializou; na tela gráfica a luz de fundo apaga/volta em ciclo (imagem visível fraca). Instalação NÃO feita, Linux intacto.
- Teste 1 em andamento: `SSDT-PNLF.aml` desativado no config.plist do pendrive (backup `EFI/OC/config.plist.antes-sem-pnlf`).
  Pendente: usuário relatar se parou de piscar e se o eMMC aparece no Utilitário de Disco.
  Se continuar piscando: investigar patches E/F (backlight) do GLKFBPatch.
  ATENÇÃO: `scripts/build-efi.py`/`atualiza-efi-pendrive.sh` ainda geram PNLF ativado — ajustar antes de regravar a EFI.

## Sessão 4 (2026-12-14) — Mojave instalado no eMMC e inicializando (sem áudio)
- Instalação concluída (`logs/sessao4/install.log`, fora do git).
- 2 panics `freed zone element modified` (kalloc.80, bit 0x100), ambos 6-11 s após o daemon `org.y13.audio`
  descarregar/recarregar o AppleHDA. Com AppleALC + GLKHdaMatch desligados (pendrive): **macOS inicia**.
- Pendrive: SSDT-PNLF, AppleALC e GLKHdaMatch desligados (backups `config.plist.antes-sem-pnlf`, `.antes-sem-audio`);
  `install/config-internal.plist` igual a ele.
- `scripts/mojave-pos-instalacao.sh` rodado via SSH: daemon de áudio desligado, EFI do eMMC = config do pendrive
  (backup na ESP `EFI/OC/config.plist.antes-sessao4`), diagnóstico em `logs/mojave-20261214-151852/`.
- Bug herdado do Y13: o first-boot nunca se apagava (o `launchctl unload` matava o script antes do `rm`) e rodava a
  cada boot → plist movido para `/Library/Y13/desativado/`; `installer/key/firstboot.sh` corrigido.
- Trabalho agora pelo Mac M3 via SSH (Claude Code exige macOS 13+); git na cópia `~/GeminiLake-Hackintosh` do Mac,
  espelhada com rsync no pendrive (montado no notebook). Regra do usuário: tudo também no pendrive.
- Patches "crumb": nunca aplicados (Find de outro layout de kernel); desligados no `build-efi.py` (sessão 4).
- `scripts/build-efi.py` alinhado (AppleALC, GLKHdaMatch desligados; PNLF ligado com BLR desde o fim da sessão 4; roda também no macOS): config gerado é
  byte a byte igual ao do pendrive. `install.sh` não instala mais o daemon de áudio (só com GLK_AUDIO_DAEMON=1).

## Próximas ações (atualizado 2026-12-15 noite — retomar na semana seguinte)
Estado da ESP do eMMC: som ligado (`-liludbg -alcdbg`), SIP desativado (FF030000),
**SSDT-PNLF DESLIGADO de novo (pedido do usuário, até resolver a tela preta; com PNLF: `config.plist.com-pnlf-ficha002`)**,
GLKFBPatch do ramo `ficha-002` (tradução do PWM; anterior em `EFI/backup-kexts/`), **sem** `-glkfbdiag`,
**sem** `-igfxblr`/`max-backlight-freq`, **sem** `-glkfbpreempt`. Backups na ESP: `config.plist.antes-*` e
`config.plist.com-*` (ver `docs/SESSOES.md`; a config estável sem PNLF é `config.plist.antes-teste-002`).
Contorno `org.geminilake.telaboot` desativado de novo (versão com espera de 240 s pronta, não testada em boot).
Pendrive: EFI ainda a antiga (sem PNLF, sem ficha 002); pasta do projeto desatualizada → sincronizar quando conectado.
GLKFBPatch: ramos `ficha-001` (diagnóstico) e `ficha-002` (brilho) em `upstream/GLKFBPatch-ficha-00N/`.
1. **Primeiro passo da semana**: testes baratos da tela preta com PNLF (config `config.plist.com-pnlf-ficha002`):
   boot sem `-v` (o Y13, com config quase idêntica e o mesmo SSDT-PNLF, não relata tela preta). Kexts RELEASE: testado
   em 15/12, tela preta igual (descartado).
2. **Tela preta no boot — causa**: não é PWM, gama nem PSR. Suspeita: estado do painel via AUX/DPCD (o ciclo muda o
   último comando AUX). Próxima ficha de diagnóstico: registrar as transações AUX (DPCD 0x600 SET_POWER, backlight
   DPCD) no boot e no ciclo.
3. Ficha 002: contra-testes pendentes (`-glkfbnopwm`, `glkfbpwm` inválido) e limitação do parser (`glkfbpwm4800`).
4. **Boot rápido sem perder o som**: a lentidão vem do `-liludbg` (sem ele: login em 51 s, sem kextcache); corrigir
   o AppleALC para achar o codec mesmo com o Lilu tarde, e sair dos builds DEBUG.
5. Atualizar `build-efi.py` (SIP, PNLF + GLKFBPatch ficha 002, sem BLR, sem `-glkfbpreempt`) e a EFI do pendrive.
6. **Desligamento lento** (trava no "System going down"; precisa forçar no botão).
7. Logo da Apple no boot (tirar `-v`). Bateria: carregamento detectado (+937 mA, 15/12); na descarga a corrente apareceu sempre −500 mA (ver se é real); com kexts RELEASE, valores fixos (4000/4000,
   "Battery Warning: Final"); testar tirar/colocar carregador. Fuso horário, teclas Fn de volume.
8. Usuário testar no uso: Bluetooth, gestos, câmera, leitor SD, USB.
9. Suspensão completa (adiada; nem o Y13 tem: "a tela não reacende" — provavelmente a mesma causa da tela preta). Hoje: `disablesleep 1` e, na tomada e na bateria, `sleep 0 displaysleep 0 hibernatemode 0 standby 0 autopoweroff 0`. A tela também não reacende de um apagar simples sem PNLF. Perfil release quando estiver tudo estável.
10. Licença própria do projeto no GitHub (decisão do usuário; sugestão BSD-3).

## Histórico das próximas ações (sessões 1-3)
1. FEITO (sessão 2): instalador extraído e verificado (18A391), pendrive completo, SHA256 do InstallESD/BaseSystem
   no pendrive conferido de novo; EFI debug com UTBMap + install.sh do eMMC gravados (`atualiza-efi-pendrive.sh`).
2. FEITO: coleta completa do Linux (`hardware/coleta-linux/`). Usuário confirmou que não há arquivos a guardar.
3. [usuário] Reiniciar e seguir `docs/primeiro-boot.md` (passo 4: conferir o eMMC no Utilitário de Disco ANTES do ERASE).
4. Depois: o Linux deixa de existir. Próxima sessão: macOS no notebook (se o Claude Code rodar no Mojave)
   ou outro computador com o pendrive. Trazer: fotos de panic, `install/install.log`, `opencore-*.txt`.
5. Pós-instalação: áudio (layout 6→7/8/66/24), brilho via SSDT `_Q06/_Q07` (`docs/teclas-fn.md`), confirmar mapa USB,
   gerenciamento de energia, perfil release.
