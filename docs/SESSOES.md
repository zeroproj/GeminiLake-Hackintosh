# Registro de sessões

Resumo cronológico das conversas, decisões do usuário e trabalho feito. Complementa `PROJECT_STATE.md`.

## Sessão 1 — 2026-12-14 (Claude Code, no próprio notebook N4020, Linux Mint 22.1)

### Decisões do usuário
- Estratégia: **primeiro a EFI base com o que já funciona (Y13 + GLKFBPatch), depois desenvolver o que falta.**
- Instalador: **opção C** — imagem do archive.org, aceita só se SHA256 bater com 10.14.0 (18A391).
  (A Apple não distribui mais 10.14.0; só 10.14.4/.5/.6 — ver `docs/instalador-fontes.md`.)
- Destino da instalação: **SSD externo USB** (eMMC com Linux não é tocado).
- Pendrive Phison 28,9 GB (antes Ventoy) liberado pelo usuário para ser apagado.
- Projeto passa a viver **também no pendrive** (`GLKMOJAVE/GeminiLake-Hackintosh/`), para trabalhar de qualquer computador.
- O usuário autorizou o uso da senha sudo do notebook de teste para operações do projeto.
  (A senha NÃO é registrada em nenhum arquivo do projeto.)

### Feito
1. Inventário de hardware (`hardware/`), dump e descompilação ACPI (`acpi/original/`, MSDM excluída).
2. Clonados GLKFBPatch (v2.3.3) e mojave-unowhy-y13; análise: mesma família de placa (mesmos caminhos ACPI).
3. `scripts/build-efi.py`: EFI debug/release derivada do Y13 (sem SSDT-BATT, sem mapa USB do Y13,
   layout-id 6 p/ ALC269VC). ocvalidate 1.0.8: sem problemas.
4. Instalador adaptado ao SSD externo (`installer/key/install.sh`, `scripts/make-key-linux.sh`),
   `scripts/extract-installer.sh` (verificação 18A391), `scripts/add-installer-to-key.sh` (etapa 2).
5. Pendrive etapa 1 gravado (MBR + FAT32 `GLKMOJAVE` + EFI debug + scripts).

6. Projeto copiado para o pendrive (`GLKMOJAVE/GeminiLake-Hackintosh/`, via `scripts/sync-pendrive.sh push`).
   `add-installer-to-key.sh` aceita pendrive já montado.

### Pendências ao fim da sessão
- **Usuário vai rodar ele mesmo** (para economizar tokens):
  `bash scripts/extract-installer.sh <dmg>` e `sudo bash scripts/add-installer-to-key.sh installer/18A391 /dev/sdb1`.
  Próxima sessão: pedir as últimas linhas desses dois comandos e validar (esperado: "OK: ... 18A391" e "Pendrive completo.").
  ATENÇÃO: se a sessão rodar de dentro do pendrive, `installer/18A391/` (~6 GB) deve ficar FORA dele
  (extrair para o disco do notebook, ex.: `bash scripts/extract-installer.sh <dmg> ~/18A391`).
- Próxima sessão começa em outro diretório: a memória automática desta sessão não é carregada; usar CLAUDE.md + PROJECT_STATE.md.
- Usuário baixando `macOS_Mojave.dmg` via torrent do archive.org.
- Teste opcional: bootar o pendrive só para ver o picker do OpenCore.
- `dpkg` do Linux com configuração interrompida (pré-existente; não mexido).

## Sessão 2 — 2026-12-14 (Claude Code rodando do pendrive, no próprio notebook N4020)

### Decisões do usuário
- Fazer as três tarefas enquanto o download terminava (binários RELEASE, verificação dos kexts, patches crumb).
- Para economizar tokens, o usuário roda ele mesmo a extração do instalador e a etapa 2 do pendrive.

### Feito
1. `build-efi.py`: binários OpenCore vêm do zip oficial do perfil; release usa RELEASE (ocvalidate OK nos dois perfis).
   Descoberto que a EFI do Y13 era mista (OpenCanopy/ResetNvramEntry RELEASE) — registro da sessão 1 corrigido.
2. Kexts conferidos byte a byte contra as releases oficiais → `docs/verificacao-efi.md`.
3. Patches "crumb" desmontados: null-guard em `_interrupt`; código i8042/LED da cave sem chamadas. Mantidos.
4. Download do `macOS_Mojave.dmg` concluído (`~/Downloads/macOS_Mojave/`, tamanho confere).

### Pendências
- Resultado de `extract-installer.sh` e `add-installer-to-key.sh` (usuário rodando).
- EFI do pendrive é a da sessão 1 (funcional); atualizar para a nova EFI debug só com autorização.
5. **Mudança de plano:** usuário decidiu instalar em single boot no eMMC interno, apagando o Linux.
   `install.sh` volta à lógica single boot do Y13 (eMMC detectado sozinho, ERASE, `bless --setBoot`).
6. Mapa USB medido (2 portas físicas: HS02/SS05 e HS06) → `UTBMap.kext` gerada pelo `build-efi.py`.
7. Carregador desconectado/conectado: ADP1 e BAT0 respondem.
8. `scripts/coleta-linux.sh` (coleta completa, sudo, sanitizada) e `scripts/atualiza-efi-pendrive.sh`.
9. Coleta completa rodada (40 arquivos em `hardware/coleta-linux/`, seriais/MACs removidos; EDID do painel
   BOE NT140WHM-N41 salvo sem serial; VBT i915 salvo; sem rdmsr). Teclas Fn → `docs/teclas-fn.md`
   (brilho vem do EC via Intel HID `_Q06/_Q07`, não do teclado).
10. Etapa 2 concluída pelo usuário; pendrive atualizado (EFI debug + UTBMap + install.sh eMMC) e hashes reconferidos.
    Usuário forneceu a senha sudo nesta sessão (NÃO registrada). Próximo passo: boot pelo pendrive e instalação.

## Sessão 3 — 2026-12-14 (Claude Code no Linux do notebook; instalação ainda NÃO feita)

### Relato do usuário
- Boot pelo pendrive OK, Recovery/instalador abriu. Na tela gráfica a **luz de fundo apagava e voltava** em ciclo
  (imagem continuava visível, fraca, com a luz apagada). Na fase de texto (verbose) não piscava. `install.sh` não rodado.
- Log do OpenCore (`opencore-2026-12-14-144701.txt`): todos os kexts injetados com Success; nada relevante (log acaba no handoff ao kernel).

### Teste 1 (autorizado pelo usuário)
- Backup: `EFI/OC/config.plist.antes-sem-pnlf` no pendrive. `SSDT-PNLF.aml` → Enabled=false. ocvalidate 1.0.8: OK.
- Se parar de piscar: causa = controle de brilho via PNLF; instalar com brilho fixo e tratar depois.
- Se continuar: suspeita nos patches E/F (backlight) do GLKFBPatch; próximo teste.

## Sessão 4 — 2026-12-14 (Claude Code em outro Mac, pendrive montado; notebook já com Mojave no eMMC)

### Relato do usuário
- `install.sh` concluiu (log completo em `logs/sessao4/install.log`; dyld cache gerado na instalação: `dyld cache: 0`).
- 1º boot pelo eMMC (sem pendrive): chegou numa tela e parou.
- 2º boot pelo pendrive escolhendo "Macintosh HD": parou ao iniciar a parte gráfica (cursor do mouse visível).

### Análise dos logs
- `panic-2019-07-01-153737.txt` (salvo pelo OpenCore do pendrive; o panic é do 1º boot pelo eMMC; relógio do RTC voltou para 2019):
  `a freed zone element has been modified in zone kalloc.80` (1 bit, 0x100, mudado em memória já liberada),
  uptime ~292 s. Vítima na pilha: SMCBatteryManager → ACPI (só alocou memória; não é necessariamente o culpado).
  **AppleHDA foi descarregado em 274,8 s e recarregado em 281,3 s**, 11 s antes do panic → é o daemon
  `org.y13.audio` herdado do Y13 (recarrega AppleHDA para o AppleALC aplicar o layout). Hipótese principal:
  uso-após-liberação no descarregamento do AppleHDA com codec ALC269VC/layout 6.
- Patches de kernel "crumb cave" e "crumb nullguard_interrupt" dão **Not Found** em todos os boots (Recovery e sistema
  instalado, kernel 18.0.0) — não estão sendo aplicados. Investigar depois (comparar Find com o kernel 18A391).
- EFI do eMMC foi copiada de `install/config-internal.plist`, que ainda tem **SSDT-PNLF ativado** (o config do pendrive tem desativado).
- Do 2º boot (pendrive) ainda não há panic salvo: o OpenCore só grava o panic no boot seguinte.

### Teste 2 (autorizado pelo usuário)
- Pendrive: `EFI/OC/config.plist` com `AppleALC.kext` e `GLKHdaMatch.kext` → Enabled=false
  (backup `EFI/OC/config.plist.antes-sem-audio`; SSDT-PNLF continua desligado). ocvalidate 1.0.8: OK.
- Sem esses kexts o AppleHDA não casa com o HDA; o daemon `org.y13.audio` desiste após 120 s ("AppleHDA never loaded").
- Usuário vai: bootar pelo pendrive (OpenCore salva panic do boot anterior, se houver) → "Macintosh HD" → esperar ~10 min.
- Se estabilizar: culpado = recarregamento do AppleHDA; remover/ajustar `org.y13.audio` no sistema instalado e
  rever layout. Se continuar travando: ler o novo panic.

### Resultado do teste 2
- Boot pelo pendrive com AppleALC/GLKHdaMatch desligados: **macOS iniciou** (relato do usuário).
- Panic do boot anterior (pendrive, áudio ligado) salvo em `panic-2019-07-01-161651.txt`: o mesmo
  `freed zone element modified` em kalloc.80 (bit 0x100), uptime 71 s, AppleHDA descarregado em 61,3 s e
  recarregado em 65,6 s → panic 6 s depois (vítima agora: AMFI/xpcproxy). 2 de 2 panics logo após o recarregamento
  do AppleHDA → **causa = recarregamento do AppleHDA (daemon `org.y13.audio`) com AppleALC/GLKHdaMatch neste hardware.**
  Áudio fica desligado até ser desenvolvido do zero.

### Preparado para rodar no Mojave (decisão do usuário: daqui em diante trabalhar do macOS)
- `scripts/mojave-pos-instalacao.sh` (sudo, no Mojave, pendrive montado): desliga `org.y13.audio`
  (move o plist para `/Library/Y13/desativado/`), copia o config.plist do pendrive para a EFI do eMMC (backup
  `config.plist.antes-sessao4` na ESP), coleta diagnóstico sanitizado em `logs/mojave-<data>/` no pendrive.
- Pendrive: `install/config-internal.plist` igualado ao config do pendrive (backup `.antes-sessao4`).

### Trabalho pelo SSH (decisão do usuário)
- Claude Code não roda no Mojave (requisito oficial: macOS 13+). Usuário optou por SSH com usuário/senha (sem chave;
  senha NÃO registrada). Wi-Fi do notebook funcionou → conexão OK. `git` não funciona no Mojave (sem CLT): cópia de
  trabalho em `~/GeminiLake-Hackintosh` no Mac M3, espelhada com rsync no pendrive. **Regra do usuário: tudo que for feito
  vai também para o pendrive.**
- `mojave-pos-instalacao.sh` rodado: daemon de áudio desligado; config do pendrive copiado para a EFI do eMMC; diagnóstico
  coletado. Correções no script: `sed` do Mojave não aceita a flag `I`; MAC com hífen (Bluetooth) não era filtrado.
- Diagnóstico: Metal OK (KBL CRB 0x87c0), Wi-Fi conectado, BT com firmware carregado, bateria 4000/4000 mAh ciclo 0.
- "O que estava errado na instalação": (1) daemon de áudio do Y13 → panic; (2) EFI interna feita com PNLF+áudio ligados;
  (3) first-boot do Y13 nunca se apagava e rodava a cada boot. Os três corrigidos no notebook e na fonte
  (`build-efi.py`, `installer/key/install.sh`, `installer/key/firstboot.sh`, `install/` do pendrive).
- Pendente: patches crumb "Not Found"; reboot sem pendrive.
- Reinício pelo SSH (autorizado), sem pendrive: **boot pelo eMMC OK**, SSH de volta em ~150 s; log do OpenCore na ESP
  confirma `Skipping add ACPI SSDT-PNLF.aml`, sem AppleALC/GLKHdaMatch; sem panic; estável após 6 min.
  DiagnosticReports: `mds_stores` crash (Spotlight) e um `shutdown_stall` no reinício — a investigar.
- Bateria (relato: sem carregador não sabe a % e avisa bateria fraca). Gravação 5 s/amostra (`logs/bateria2-*.txt`):
  sem carregador → `100%; discharging; (no estimate)` e **`Battery Warning: Final`**; na maior parte do tempo `pmset` dizia
  "charged" mesmo com ExternalConnected=No; CurrentCapacity 4000 → 3920 → 4000; valores mudam só a cada ~2 min;
  Amperage -500 mA (codificado como uint64) e AvgTimeToEmpty 480 min coerentes. No Linux: 58%, Charging, 2320/4000 mAh.
  Campos EC: B1ST(8) @0x8C, B1CR/B1RC/B1VT(16) em offsets ímpares 0x8D/0x8F/0x91 (ECEnabler lê byte a byte).
  Próximo: SMCBatteryManager DEBUG + `-vsmcdbg` para ver os valores crus do _BST.
- Tela apagada não volta (limitação documentada do GLKFBPatch; também no Y13). Contorno aplicado:
  `pmset -a displaysleep 0 sleep 0 powernap 0 hibernatemode 0 standby 0 autopoweroff 0` (antes salvo em `logs/pmset-antes-*.txt`).
- Teste com kexts DEBUG (autorizado; `scripts/efi-bateria-debug.sh on`, backup RELEASE em `EFI/backup-bateria-release/` na ESP;
  desfazer com `off`). Logs do SMCBatteryManager saem no `dmesg` (não no `log show`): detecta certo ADP1/BAT0
  ("battery 0 discharging", externalPowerConnected 0), mas não imprime os valores crus do _BST.
- **Achado principal (powerd, `pmset -g log`)**: a cada desconexão aparece `BatteryHealth Warning level: 3 time: -1 cap: 0`
  — o powerd vê **capacidade 0** por um instante e liga o aviso Final, que só some no próximo refresh completo (~2,5 min,
  `Warning level: 1 cap: 4000`). Nem toda desconexão gera o "cap: 0" (no boot DEBUG não apareceu).
  Hipóteses: leitura transitória do EC (B1RC/B1FC = 0) logo após `_QA0`/Notify, ou bit 2 (crítico) em B1ST.
- "(no estimate)": continua sem estimativa após >2 min (PostDischargeWaitSeconds=120) com AvgTimeToEmpty=480 no ioreg;
  o powerd não recebeu novos eventos da bateria depois da troca de fonte. Gravação longa (15 min) em andamento.
- Próximo passo provável: instrumentar o _BST/_BIF (ACPIDebug ou SSDT que guarda o último valor válido) para ver o cru.
- Gravação longa (15 min, `logs/bateria-longa-*.txt`): estimativa aparece após ~3,5 min; % cai (100→98%);
  CurrentCapacity cai em degraus de 40 mAh (1% de 4000) — o EC estima por porcentagem. Amperage fixo em -500 mA
  (vem do próprio EC: o SMCBatteryManager 1.3.8 não tem constante 500; só calcula pelo delta se a taxa for 0/0xFFFFFFFF).
  Código do SMCBatteryManager: restante 0/inválido → vira 1 mAh ("hack 1") → explica o `cap: 0` / aviso Final.
- **SSDT-BATFIX** (`acpi/custom/`, iasl 20260408 via Homebrew no Mac M3): envolve o _BST (renome _BST→XBST no DSDT,
  patch do Y13 reativado): restante 0 → B1DC×BPCN/100 ou último válido; B1CR com sinal; ignora bit crítico se restante
  > B1FC/25. Testado no acpiexec (DSDT original com o renome): executa sem erro AML. `build-efi.py` inclui o SSDT.
- `scripts/mojave-atualiza-efi-interna.sh [debug|release]`: grava EFI/<perfil> do projeto na ESP do eMMC, com backup
  completo em `/EFI-backup-<data>/` e checagem de que o SMBIOS é o mesmo.
- EFI nova gravada no eMMC (autorizado; backup `/EFI-backup-20261214-162810` na ESP). Log do OpenCore: patch
  `_BST to XBST (SSDT-BATFIX)` aplicado (count 1) e SSDT BATFIX (458 B) inserido; sem erros ACPI no dmesg.
  Na bateria: 93%, estimativa 7:02 após 3 min; nenhum `Warning level: 3` desde o SSDT (último às 15:53, antes dele).
  Gravação longa agora em `~/glk-logs/` no notebook (o pendrive não estava conectado após o reinício).
- Patches crumb: Find montado para outro layout de kernel (ver `docs/verificacao-efi.md`); desligados no `build-efi.py`.
- Brilho (investigação, só leitura): GLKFBPatch trata backlight com patches E (`hwSetBacklight` → registradores GLK
  BXT_BLC_PWM_FREQ1/DUTY1 0xC8254/0xC8258) e F (`hwGetCRTC` lê DUTY) — "a confirmar por máquina". O diagnóstico
  (`/var/log/glkfb-*.txt`, inclui BLC ctl/freq/duty) só roda com o boot-arg `-glkfbdiag` (não estava ligado).
  Plano: boot de teste com SSDT-PNLF ligado + `-glkfbdiag` para medir FREQ/DUTY durante o pisca-pisca.
- **Brilho resolvido** (autorizado, 3 reinícios). Com PNLF + `-glkfbdiag`, registradores (`logs/brilho/`):
  firmware/Linux usam BXT_BLC_PWM_FREQ1 = 96000 (19,2 MHz/96000 = 200 Hz); o FB Kaby Lake gravava
  FREQ1 = 90964590 = (1388<<16)|622 (formato KBL BLC_PWM_PCH_CTL2) → período de ~4,7 s = o pisca-pisca.
  `-igfxblr` (WhateverGreen BLR) sozinho usou como alvo o FREQ1 já corrompido (0x07ED3400); com a propriedade
  `max-backlight-freq` = 96000 (IGPU `PciRoot(0x0)/Pci(0x2,0x0)`, 4 bytes LE) → FREQ1 96000, DUTY 43020 (44%).
  Usuário confirmou: sem pisca-pisca, controle de brilho funciona. `build-efi.py` atualizado (PNLF ligado, `-igfxblr`,
  `max-backlight-freq`); config gerado gravado na ESP (backups `config.plist.antes-*` na ESP).
- Boot automático: perfil debug passou de Timeout=0 (esperava Enter) para 5 s (pedido do usuário).
