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
- **Som resolvido sem recarregar o AppleHDA** (autorizado, vários reinícios). Logs em `logs/som/`.
  Teste A (AppleALC + GLKHdaMatch ligados, kexts RELEASE): AppleHDA recebe o layout padrão (15073 B), sem som.
  Com Lilu/AppleALC DEBUG + `-alcdbg -liludbgall`: AppleALC entrega o layout 6 (1606 B) e o som aparece.
  Causa (log + código `kern_alc.cpp` 1.9.8): o AppleALC só procura o codec se vir o IOHDAFamily/AppleHDAController
  carregarem ANTES do AppleHDA. Quando o Lilu ativa tarde ("processing already loaded kexts"), o 1º kext visto é o
  AppleHDA: `processKext` só faz `grabControllers` (já com o device-id traduzido 3198→A170 pelo
  HwFactoryPrefixTranslation do GLKHdaMatch) e nunca `grabCodecs` → sem rota de recursos → layout padrão.
  É o mesmo motivo do daemon do Y13 recarregar o AppleHDA. Testes: DEBUG sem flags → falha; só `-alcdbg` → falha;
  `-liludbg -alcdbg` → **3 de 3 boots com som** (18:08, 18:19, 18:30): alto-falante, fone e microfone internos
  (o microfone não funcionava no Y13). `build-efi.py`: AppleALC/Lilu DEBUG, AppleALC + GLKHdaMatch ligados,
  `-liludbg -alcdbg`. É contorno de tempo; correção definitiva fica para depois.
- Lilu/AppleALC DEBUG com `-liludbgall` deixam o boot ~2 min mais lento (log no console `-v`).
- **Tela preta no boot (novo, em investigação):** desde que o AppleALC foi ligado, em vários boots a tela de login
  fica pronta (loginwindow `dtDisplayTransitionComplete`) mas o painel fica preto por minutos; mudar o brilho pelo
  SSH (ferramenta `brilho`, IOKit, compilada no Mac M3 para x86_64) não acendeu. A tela acendeu sozinha em 2 boots e,
  num terceiro, no instante em que o desligamento começou. `-glkfbdiag` (`logs/tela/`): DBUF/PWR_WELL/DDI_A/PLANE/
  PIPECONF/PP todos ligados de 2 a 300 s; FREQ1 = 0x07ED3400 (resto KBL do boot anterior) até 45 s, corrigido para
  96000 aos 60 s pelo `-igfxblr`; DUTY1 = 96000 (= FREQ, brilho 100%). Muitas alternâncias `setPowerWellState`
  ON/OFF aos ~62 s. Sem conclusão; próximo: anotar a hora em que a tela acende e comparar com a trace.
- `shutdown_stall` (11 relatórios hoje; `logs/tela/stall/`, convertido com `spindump -i`): restavam só imagent,
  UserEventAgent, securityd, diskarbitrationd — nenhum driver aparece. A demora longa deve estar na fase de
  desligamento dos drivers (não coberta pelo relatório).
- Item 10 (tela que não volta / suspensão): `upstream/GLKFBPatch/docs/framebuffer.md` — no despertar o caminho
  completo `initDisplayEngine` do KBL roda de novo e grava valores que o GLK rejeita; precisa portar a sequência de
  inicialização de vídeo do GLK (i915 `bxt_display_core_init`). Primeiro passo planejado: apagar só a tela pelo SSH
  com `-glkfbdiag` (trace de `clientNotify` DORT/REVEIL) e ver qual etapa quebra.
- **Apagar só a tela funciona** (autorizado). Teste com `-glkfbdiag` (`logs/tela/sono2/`): `pmset displaysleepnow`
  às 19:12:08 (t≈90 s do FB) → PP_CONTROL 2, PP_STATUS 0, DDI_A/PLANE/PIPECONF e BLC_PWM_CTL1/FREQ1/DUTY1 todos 0;
  `caffeinate -u` às 19:12:29 → tudo restaurado igual a antes (BLC 80000000/96000/96000, PP_STATUS 80000008).
  Visual (tela acesa): apagou às 19:20:38 e voltou às 19:20:58 com imagem normal (usuário confirmou). Diferente do
  que o GLKFBPatch documenta para o Y13; resta testar a suspensão completa (tampa). `pmset -a displaysleep 10`
  configurado (antes 0; `logs/pmset-antes-displaysleep.txt`).
- **Suspensão completa (item 10), 2 testes** (autorizados; `logs/tela/suspensao1/`, `suspensao2/`). `pmset sleepnow`
  → entra em S3, DarkWake por "LID0 XHC" e, com tecla, FullWake ("Display is turned on"), mas **tela preta**.
  Antes de suspender: PWR_WELL_CTL2 7003000c, CDCLK_CTL 0030027a, DDI_A/PLANE/PIPECONF/PP ligados. Depois (DarkWake):
  PWR_WELL_CTL2 **50000000** (pedidos de energia do vídeo desligados), CDCLK_CTL **00300278** (reprogramado pelo
  driver KBL), DDI_A 00000081, plano/pipe/painel/backlight desligados. As janelas do `-glkfbdiag` (até 300 s)
  terminaram antes do FullWake nos dois testes: falta o estado DEPOIS do despertar completo → precisa de dump sob
  demanda. Depois da suspensão com falha o reinício pelo SSH travou (~10 min, desligamento forçado pelo usuário).
  Usuário observou: na tela preta do boot a luz de fundo fica ACESA sem imagem (descarta hipótese do brilho 100%).
- Sessão encerrada a pedido do usuário; suspensão adiada. Próximas ações em `PROJECT_STATE.md`.
- **Tela preta no boot: não é o AppleALC** (autorizado). Boot com AppleALC + GLKHdaMatch desligados e sem
  `-glkfbdiag` (config salvo em `config.plist.antes-teste-sem-som` na ESP): tela preta do mesmo jeito.
  **Correlação forte com o `kextcache`** (`logs/tela/kextcache/`): em quase todo boot o kextd roda
  `kextcache -F -system-prelinked-kernel`, que leva 6-8 min (≈1000 `SecTrustEvaluate` com falha
  "TemporalValidity": certificados de assinatura de 2018 fora da validade na data atual). A tela acende quando ele
  termina: boot 18:08 → fim ~18:17; 19:09 → 19:18:49 (tela ~19:17); 20:24 → 20:33:59 (tela ~20:33). Boots com
  kextcache instantâneo (16:48, 17:16) tiveram a tela normal. A hipótese "reiniciei antes de ele terminar" caiu:
  com o cache pronto (20:33:59) e sem mudar a EFI, o boot seguinte (20:38) rodou o kextcache de novo
  (20:40:13 → 20:47:19, sem criar prelinked novo). Falta saber por que o kextd o dispara sempre (suspeita: kexts
  injetados pelo OpenCore) e se a demora vem das falhas de certificado (testar SIP parcial `csr-active-config`
  01000000 num boot, ou acertar a validação). **Som desligado no momento** (só para o teste).
- **SIP parcial não acelera o kextcache** (autorizado; `logs/tela/sip-parcial/`). `csr-active-config` 01000000
  (Kext Signing: disabled confirmado por `csrutil status`) + som religado: boot 20:51:53, login pronto 20:55:08,
  kextcache até 21:01:47 (~7 min), 2562 falhas TemporalValidity — igual ou pior. Som OK (layout 1606 B, alto-falante e
  microfone). Config da ESP voltou para `csr-active-config` 00000000 (vale no próximo boot; sem reinício).
  Próximas hipóteses: descobrir por que o kextd dispara o kextcache em todo boot; a data atual invalidar os
  certificados de 2018 (teste possível: boot com a data do sistema anterior à expiração, só para medir).
- **Causa provável da tela preta no boot encontrada (só leitura, sem mudanças).**
  - 49 kexts carregados vieram do **disco**, não do kernelcache (`OSBundlePrelinked` = falso, ferramenta
    `kinfo`). Entre eles: AppleIntelKBLGraphicsFramebuffer, AppleIntelKBLGraphics, IOAcceleratorFamily2, AGPM,
    AppleBacklight, AppleHDA e triggers.
  - Os mesmos kexts **estão** no prelinkedkernel do disco (descompactado no Mac: 286 kexts).
  - XNU 4903 (`OSKext.cpp`): quando o registro do IOKit fica quieto, `considerUnloads()` agenda em **60 s** um
    `flushNonloadedKexts(true)`, que descarta os kexts do cache ainda não carregados. Aqui o espaço de usuário
    demora (distnoted aos 61 s; kextd às 20:53:04, ~71 s; personalidades às 20:53:18). Os drivers de vídeo são
    pedidos depois do descarte, então o kextd os carrega do disco, um a um e devagar (framebuffer 20:53:32,
    acelerador 20:54:07, AGPM 20:54:22; "kextd stall (60s): AGPMEnabler, IGPU").
  - `considerRebuildOfPrelinkedKernel` vê kext carregado do disco ("com.apple.kext.triggers triggered rebuild")
    e manda o kextd rodar `kextcache -F` (baixa prioridade, ~7 min). A tela acende quando ele acaba.
  - `boot-kernelcache-adler32` = 0 (efeito do OpenCore; não é o gatilho).
  - Correção proposta, **não aplicada**: patch de kernel no OpenCore trocando o atraso fixo de 60 s
    (`movabs rbx, 0xDF8475800` em `OSKext::considerUnloads`, único no kernel e no prelinkedkernel) por 600 s.
    Find `SLsAWEf4DQAAAA==`, Replace `SLsAcMmyiwAAAA==`, kernel 18.x.
- **Patch 60 s → 600 s aplicado na ESP interna (autorizado) e testado** (`logs/tela/unload-delay/`).
  - Boot 23:18:56. OC: "Kernel patcher result 19 ... Success".
  - Todos os 157 kexts vieram do cache; nenhum do disco. Nenhum `considerRebuild` e nenhum `kextcache`.
  - Framebuffer KBL carregado às 23:20:28; login pronto (dtDisplayTransitionComplete) às 23:21:10, ~2 min.
  - **Mas a tela continuou preta** (backlight aceso, sem imagem; relato do usuário). O boot ficou bem mais rápido,
    porém a tela preta tem outra causa: o driver de vídeo não liga a imagem no primeiro acendimento. Antes, a tela
    acendia perto do fim do kextcache, provavelmente por coincidência com outro evento.
  - Backup: `config.plist.antes-unload-delay`.
- **Efeitos colaterais do patch 600 s.**
  - **Som parou.** O Lilu só inicializa no `PE_initialize_console(kPEEnableScreen)`, junto com o vídeo, quando o kextd
    manda as personalidades (~23:20:27). Com o cache intacto, o IOHDAFamily e o AppleHDAController carregam do cache
    antes disso (a personalidade do GLKHdaMatch já está no cache), e o AppleALC só vê o AppleHDA (23:20:34). Resultado:
    `grabControllers` sem `grabCodecs` e nenhum dispositivo de áudio. O contorno de tempo antigo dependia de esses
    kexts virem do disco depois do Lilu.
  - **Tela preta ≠ kextcache.** Com o login pronto, dois ciclos `pmset displaysleepnow` + `caffeinate -u`:
    no 2º (23:29:00) a imagem apareceu (confirmado pelo usuário). O framebuffer não liga a imagem no primeiro
    acendimento; um ciclo apagar/acender corrige.
- **Contorno da tela preta instalado no Mojave (caminho 1, autorizado; sem reinício ainda).**
  - `scripts/mojave/glk-tela-boot.sh` → `/usr/local/libexec/`; `org.geminilake.telaboot.plist` → `/Library/LaunchDaemons/`.
  - No boot, espera `loginwindow` + `WindowServer`, aguarda 20 s e faz 2 ciclos `pmset displaysleepnow` / `caffeinate -u`.
    Log em `/var/log/glk-tela-boot.log`.
  - Para remover: apagar os dois arquivos.
- **Ajustes do contorno da tela.**
  - Bug: a função `log` do script escondia `/usr/bin/log`; corrigido.
  - Ciclos 8 s após a tela de login pronta (00:07:20) **não** trouxeram a imagem. Ciclos ~30 s ou mais depois
    (23:54, 00:10) trouxeram (confirmado pelo usuário).
  - Script agora espera 45 s e faz o 2º ciclo 40 s depois do 1º.
- **Volta ao estado com som (autorizado).** ESP interna: `config.plist.antes-unload-delay` restaurada (sem o patch de
  600 s; a versão com patch foi guardada em `config.plist.com-patch-600s`) e SIP desativado a pedido do usuário
  (`csr-active-config` FF030000). Boot 02:02:08: login pronto 02:05:40, ciclos da tela 02:06:25 e 02:07:16, **som OK**
  (Internal Speakers/Microphone), kextcache rodando de novo. Script da tela mantido.
- **15/12, boot da manhã: "ligou normal" (usuário).** Boot 08:57:57, login pronto 09:01:18, ciclos do script 09:02:03
  e 09:02:54, kextcache 09:00:35 → 09:07:32, som OK. A imagem veio antes do fim do kextcache, o que indica que foi
  o script que a trouxe.
- **Contorno da tela não é confiável.** Boot 09:22:24 (sem patch, com kextcache): os ciclos do script em 09:26:24 e
  09:27:15 **não** trouxeram a imagem. Ciclo manual às 09:29:12 (10 s apagada) trouxe, com o kextcache ainda
  rodando, então não foi o fim do kextcache. Sem padrão claro de tempo (sucessos com 2,5 a 7 min de boot, falhas com
  2,4 a 5 min). Próximo passo: sysctl no GLKFBPatch para despejar os registradores de vídeo sob demanda e comparar
  tela preta × imagem (serve também para a suspensão).
- **15/12: pasta do projeto apagada por engano no Mac (Lixeira também esvaziada).** Restaurada a partir da cópia
  `git archive` de 0b95979 montada para a revisão do MiniMax, mais a nota de 86d7457. Faltam: histórico do git,
  `upstream/` (exceto `GLKFBPatch/src` e `docs`), logs, `dmidecode.txt`, EDID e SMBIOS local. Recuperar do pendrive
  (7dbf61c) quando ele for reconhecido no Mac. Os arquivos `/var/log/glkfb-*` dos boots de 14/12 seguem no notebook.
- **Revisão do MiniMax M3:** `docs/revisao-minimax-2026-12-15.md`. Pontos úteis: usar o próprio `-glkfbdiag`
  (VIVANT/FIGE, `shot`, trace antes e depois do ciclo DORT/REVEIL); `-glkfbpreempt` está fora da lista
  recomendada do GLKFBPatch (preempção ligada; hipótese de GPU travando no 1º desenho); consertar o AppleALC
  (procurar codec já publicado); gerador defasado. Erro dele: o relógio está certo (dez/2026); quem venceu foram
  os certificados.
- **Boot de diagnóstico 1** (`msgbuf` ignorado pelo kernel RELEASE: `kern.msgbuf` = 16384). Log mostra
  "IGPU: stalling for module" e "HDEF: stalling for module" só depois de "Switching to late startup (user-space)
  kext loading policy" (~85 s).
- **Boot de diagnóstico 2, sem `-liludbg -alcdbg` (09:49:44): login pronto às 09:50:35 (51 s).** kextd às
  09:50:10, framebuffer `start` às 09:50:12, nenhum kextcache, sem som (esperado). **A lentidão do boot era a
  depuração do Lilu (`-liludbg`)**: o espaço de usuário demorava ~70 s, os kexts passavam do descarte de 60 s e
  vinham do disco, disparando o kextcache.
- **Boot de diagnóstico 3, com `-glkfbdiag` (09:53:32), tela preta.** As 2 piscadas do script (09:55:07 e 09:56:07)
  e 1 ciclo manual (09:57, 10 s apagada) não trouxeram imagem; um 2º ciclo manual (09:58, 20 s apagada) trouxe.
  Arquivos: `logs/tela/diag-boot3/glkfb/`. **O hardware de vídeo está idêntico com tela preta e com imagem:**
  pipe varrendo (VIVANT), plano ligado (84000400), DDI, painel (PP 80000008), luz de fundo e power well iguais em
  t=180 (preta) e t=300 (com imagem). O endereço do plano alterna entre 409a0000 e 40dc0000 o tempo todo (o
  WindowServer troca de buffer normalmente, mesmo com a tela preta). Conclusão: o problema **não** é o display
  engine nem o link; é o **conteúdo** dos buffers (os quadros que a GPU entrega saem pretos), e o ciclo faz o
  WindowServer refazer algo na renderização. Captura da imagem não foi possível (superfície fora da aperture e não
  contígua). Próximo teste: tirar `-glkfbpreempt` (preempção da GPU ligada, `preemptionTimeout 400 us` no log), fora
  da lista recomendada do GLKFBPatch.
- **Sem `-glkfbpreempt` (10:04:16; log: "Graphics Scheduler Preemption Disabled!"): tela preta igual.** A preempção
  não é a causa. ESP: backup `config.plist.antes-sem-preempt`; boot-args atuais sem `-glkfbpreempt` e sem `-glkfbdiag`.
- **O que decide é o tempo com a tela apagada.** Ciclos com 8-10 s apagada falharam em todos os casos (script e
  manual); 20 s (09:57:38) e 25 s (10:07) trouxeram a imagem. No log, ciclo curto e longo geram as mesmas mensagens
  do framebuffer (Wake→Doze, Doze→Wake, "Complete modeset", "Restoring gamma"). `fence_timeout ... prodding
  blockFenceInterrupt` do IOAcceleratorFamily2 aparece o boot todo, com ou sem imagem (não distingue).
- **Script ajustado** (autorizado): 10 s após a tela de login, um único ciclo com 30 s de tela apagada. Instalado em
  `/usr/local/libexec/glk-tela-boot.sh` (anterior em `.antes-30s`).
- **Som devolvido** (autorizado; ESP backup `config.plist.antes-volta-som`). Boot-args: normais + `-liludbg -alcdbg`,
  sem `-glkfbpreempt`, sem `kextlog`/`io`/`-glkfbdiag`. Boot 10:13:08: imagem apareceu sozinha antes do script
  (usuário); som OK (alto-falante e microfone internos); kextcache rodando (caminho lento, esperado). Script novo:
  tela de login pronta 10:16:42, apagou 10:16:52, acendeu 10:17:25. Pendência: o script apaga a tela mesmo quando
  ela já tem imagem.
- **Origem dos boots:** a ESP interna tem log da OpenCore (`opencore-2026-12-15-*`, hora UTC) de todos os boots de
  hoje, inclusive o de 10:13 (log 12:11:31 UTC): nenhum veio do pendrive.
- Boot de 10:13 (com o conserto do brilho): imagem sozinha; depois do ciclo do script (30 s) a tela ficou preta e
  ciclos de 30 s e 45 s não trouxeram de volta; acendeu no desligamento. A teoria "tempo apagada decide" caiu.
- **Teste sem o conserto do brilho** (autorizado; ESP backup `config.plist.antes-sem-brilho`; sem `-igfxblr` e sem
  `max-backlight-freq`, SSDT-PNLF mantido): boot 1 (10:26) imagem sozinha, logo da Apple e login; pisca-pisca da
  luz de fundo de volta (esperado). Boot 2 (~10:32): login sozinho.
- **Teste sem o conserto do brilho: tela preta voltou** (boot 11:45; usuário: "até agora nada"). O conserto do
  brilho não é a causa. Bisseção cumulativa (pedido do usuário: ir removendo até achar): passo 2, SSDT-PNLF
  desligado (ESP backup `config.plist.antes-sem-pnlf`), conserto do brilho continua fora.
  Sem PNLF: boot 1 (11:54:34) login sozinho às 11:58:02; tela voltou após o ciclo do script.
  Sem PNLF: boot 2 login sozinho; luz de fundo sem pisca-pisca (sem PNLF o macOS não mexe no brilho).
  Boot 2: som OK; tecla/controle de brilho não muda nada (esperado sem PNLF).
  Sem PNLF: boot 3 login sozinho. **3 de 3 sem tela preta.**
- **Conclusão da bisseção (provável, a confirmar com mais uso):** a tela preta no boot vem do **SSDT-PNLF**
  (controle de brilho do macOS). Sem `-igfxblr`/`max-backlight-freq` mas com PNLF: tela preta (boot 11:45).
  Sem PNLF: 3 boots seguidos com login sozinho, luz de fundo sem pisca-pisca, som OK; brilho fixo (tecla não
  muda nada). Próximo: refazer o controle de brilho sem causar a tela preta; o contorno `org.geminilake.telaboot`
  provavelmente pode sair.
- **Contorno da tela desativado** (autorizado): `org.geminilake.telaboot.plist` movido de `/Library/LaunchDaemons/`
  para `/usr/local/libexec/desativados/` (script `/usr/local/libexec/glk-tela-boot.sh` mantido). Para reativar:
  mover de volta (root:wheel 644) e reiniciar.
- **Pendrive atualizado** (autorizado): EFI igual à interna (config, Lilu/AppleALC DEBUG; backup em `EFI-backup-20261215/` no pendrive), `install/config-internal.plist` igual à interna, pasta do projeto em 572f8ba.
- **Diagnóstico do brilho, boot A** (autorizado; ESP backup `config.plist.antes-pnlf-diag`; PNLF ligado + `-glkfbdiag`,
  sem `-igfxblr`): tela preta voltou (confirma o PNLF) e a imagem apareceu sozinha ~1 min depois, com pisca-pisca.
  Arquivos em `logs/brilho/diag-pnlf-A/` (`bootA.txt` = log do boot; `boot1210.txt` = boot sem PNLF com imagem).
  - Brilho: antes do FB, FREQ1 0x07ED3400 / DUTY1 0x75A5 (= `AppleBacklightAtBoot` 30117, sobra do boot anterior);
    depois do FB, FREQ1 0x056C02E0 (formato KBL: 1388<<16|736 → período ~4,7 s) e DUTY1 0x02E00186 → pisca-pisca.
  - Log do kernel, WindowServer e loginwindow **iguais** no boot preto e no bom (mesmas mensagens de gama, flips,
    `fence_timeout`, "Surface testing disallowed updates"; corebrightnessd falha nos dois). O que difere não aparece
    no log nem nos registradores despejados hoje.
  - Hipóteses abertas: (1) painel em PSR (auto-refresh) congelado num quadro preto — registradores PSR
    (EDP_PSR_CTL 0x6F800, EDP_PSR_STATUS 0x6F840) não estão no despejo; `-nopsr` nos boot-args veio do Y13 e não se
    sabe quem o lê; (2) tabela de gama (LUT) preta — conteúdo da LUT não está no despejo.
- **Notebook dormiu (tampa) e o Wi-Fi não voltou**; reiniciado pelo usuário (13:50, ainda com PNLF + `-glkfbdiag`).
  Voltou com outro IP: **192.168.0.12** (chaves SSH conferidas: as mesmas do .46). Config estável reaplicada na ESP
  sem reiniciar (sem PNLF, sem `-glkfbdiag`, com som; backup do diag em `config.plist.com-pnlf-diag`). Repouso:
  usuário prefere deixar como está (não fechar a tampa; `disablesleep` não aplicado).
- Ficha 001 despachada ao MiniMax M3 (OpenCode, ramo `ficha-001` em `upstream/GLKFBPatch-ficha-001`). 1ª tentativa
  parou sem código (permissão de leitura fora da pasta); headers copiados para `.ref/` e redespachada.
- **Ficha 001 concluída e testada** (autorizado; ESP backup `config.plist.antes-teste-001`, GLKFBPatch antigo em
  `EFI/backup-kexts/GLKFBPatch.kext.antes-001`; GLKFBPatch novo do ramo `ficha-001`, 8017fb8, fica instalado).
  Boot 15:19 com PNLF + `-glkfbdiag`: tela preta. Despejo m1 (tela preta) × m2 (depois do ciclo de 30 s, imagem
  com pisca-pisca). Arquivos em `logs/brilho/teste-001/`.
  - **Causa da tela preta identificada**: com PNLF, o framebuffer do macOS **não faz a configuração inicial da
    tela**. Na tela preta: PLANE_SURF_1_A = 0 (ainda a superfície de texto do boot, linear, já apagada),
    PLANE_CTL 84000000, GAMMA_MODE 0 com a paleta inteira zerada (nunca programada), PWM ainda com os valores do
    boot (FREQ1 07ED3400 / DUTY1 75A5). Depois do ciclo: PLANE_SURF 40DC0000 (X-tiled, WindowServer),
    PLANE_CTL 84000400, GAMMA_MODE 1 (10 bits, tabela programada), PWM 056C0000/02E00000 (53%).
  - **Descartados**: PSR (EDP_PSR_CTL inativo e PSR_STATUS IDLE nos dois); imagem preta na memória; tabela de gama
    errada (ela simplesmente ainda não foi programada).
  - Correção da anotação do boot A: "hardware idêntico" valia para os despejos depois que a imagem apareceu.
  - Próximo: achar o que no caminho do brilho (PNLF → AppleBacklightDisplay/AppleIntelFramebuffer) impede a
    configuração inicial da tela no boot, e escrever a ficha de correção.
  - Config estável reaplicada (sem PNLF, sem `-glkfbdiag`) e notebook reiniciado.
- **CORREÇÃO da conclusão do teste 001** (mesmo dia, revisão dos arquivos): o despejo m1 foi feito 88,6 s depois do
  FB carregar, **antes** do WindowServer assumir (~91,8 s). Por isso ele mostrava o plano na superfície do boot.
  Nas etapas automáticas t=120…240 s a tela **continuava preta** e o hardware já estava configurado (PLANE_SURF
  40DC0000/409A0000 X-tiled, GAMMA_MODE 1 com tabela, PSR inativo). A frase "o framebuffer pula a configuração
  inicial" está **errada**.
  - Diferença real entre t=120 (preta) e t=300 (imagem, depois do ciclo), fora contadores e cursor: **só o PWM**.
    Preta: BXT_BLC_PWM_FREQ1 056C02E0 / DUTY1 02E00186. Imagem: FREQ1 056C0000 / DUTY1 02E00000
    (e DP_AUX_CH_CTL_A, tamanho da última mensagem AUX). Valores em formato KBL (1388<<16|736 e 736<<16|390) gravados
    em registradores BXT. Hipótese nova: a luz de fundo fica num estado inválido do PWM até o ciclo reprogramá-lo.
  - Falta a referência: os mesmos registradores num boot **sem** PNLF (imagem normal) com `-glkfbdiag`.
- **Publicado no GitHub** (autorizado; públicos, conta `zeroproj`), depois de varredura sem senha/serial/SMBIOS/MAC/
  e-mail no histórico: projeto em https://github.com/zeroproj/GeminiLake-Hackintosh (ramo `master`) e fork do
  GLKFBPatch em https://github.com/zeroproj/macOS-Mojave-Gemini-Lake-Kext (ramo `ficha-001`, créditos e BSD-3 do
  3CatSpam preservados). Projeto ainda sem licença própria (decisão pendente do usuário).
- **Boot de referência sem PNLF com `-glkfbdiag`** (autorizado; ESP backup `config.plist.antes-ref-001`, reaplicado
  depois). Imagem desde o início, boot rápido. Arquivos em `logs/brilho/ref-001-sem-pnlf/`. WindowServer assume a
  tela ~82 s depois do FB carregar.
  - PWM com imagem normal (t=120, t=180, despejo m1): CTL1 80000000, **FREQ1 = DUTY1 = 056C056C**. O FB KBL grava o
    formato do registrador BLC_PWM_PCH_CTL2 do Kaby Lake (freq 1388 << 16 | duty 1388 = 100%) no endereço 0xC8254,
    que no Gemini Lake é BXT_BLC_PWM_FREQ1; e algo parecido em 0xC8258 (DUTY1). Como FREQ1 = DUTY1, o PWM fica em
    100% constante: imagem, sem pisca-pisca, brilho fixo.
  - Com PNLF o macOS ajusta o brilho: FREQ1 056C02E0 (1388 << 16 | 736) e DUTY1 02E00186. Em contagens BXT:
    período ~4,7 s e ciclo de ~53% → pisca-pisca; o motivo exato de ficar preto até o ciclo ainda está em aberto
    (talvez o contador do PWM não recarregar sem desligar/ligar o CTL1).
  - **Conclusão**: a tela preta e o pisca-pisca vêm do PWM gravado no formato do Kaby Lake. Correção provável
    (ficha 002): o GLKFBPatch interceptar as gravações do FB em 0xC8254/0xC8258 e traduzir para o formato BXT
    (FREQ1 = período real em contagens, DUTY1 = proporção pedida × FREQ1).
- **Ficha 002 (PWM no formato do Gemini Lake) implementada e revisada**: ponto da gravação errada achado na
  desmontagem do FB (`LightUpEDP` 0x4651f grava `(máx << 16) | nível` em 0xC8254; também CamelliaTcon2 e o
  `hwSetBacklight` original). MiniMax M3 implementou rotas em `WriteRegister32` e `hwGetCRTC` (src/backlight.cpp);
  Codex: R1 (7 achados) e R2; um MÉDIO aceito como limitação (parser de `glkfbpwm`). Kext em
  `scratchpad/build-002`. Aguardando autorização para o teste no notebook.
- **Teste da ficha 002 no notebook** (autorizado; ESP backup `config.plist.antes-teste-002`, GLKFBPatch anterior em
  `EFI/backup-kexts/GLKFBPatch.kext.antes-002`; registros em `logs/brilho/teste-002/`).
  - Correção ativa (patch E OK, rotas WriteRegister32 e hwGetCRTC instaladas). Aos 82 s o FB gravou 0x056C02E0 e a
    rota gravou FREQ1 96000 (200 Hz) / DUTY1 50904 (53%), CTL1 ligado.
  - **Brilho validado pelo usuário**: tecla de brilho funciona do mínimo ao máximo, **sem pisca-pisca**
    ("perfeito.. tudo funcional"). Com brilho 1024/1024: FREQ1 = DUTY1 = 0x17700 (100%).
  - **A tela preta no boot continua**, também sem `-glkfbdiag` e com o PWM já certo desde o primeiro momento: logo,
    não é o PWM. O ciclo de tela (`pmset displaysleepnow` 30 s + `caffeinate -u`) traz a imagem; um ciclo aos 2 min
    de boot **falhou**, outro aos 5 min funcionou. O único sinal que muda com o ciclo é o último comando AUX
    (DP_AUX_CH_CTL_A, tamanho da mensagem 3 → 1): suspeita no estado do painel via AUX/DPCD.
  - Leitura de brilho no boot: `hwGetCRTC` devolve nível 0 porque o firmware deixa FREQ1 0x07ED3400 / DUTY1 0x75A5
    (valores sem sentido); depois do login o macOS aplica o brilho salvo (819/1024).
  - Config agora: PNLF ligado + GLKFBPatch da ficha 002, sem `-glkfbdiag` (backup da versão com diagnóstico:
    `config.plist.com-teste-002-diag`). Script automático do ciclo ainda desativado.
- **Contorno da tela preta reativado** (autorizado, "faz 1"): `glk-tela-boot.sh` agora espera, além da tela de
  login pronta + 10 s, o boot completar 240 s (`MIN_UPTIME`) antes do ciclo de 30 s (o ciclo aos 2 min falhou, aos
  5 min funcionou). Instalado em `/usr/local/libexec/glk-tela-boot.sh` (anterior em `.antes-4min`) e
  `org.geminilake.telaboot.plist` de volta em `/Library/LaunchDaemons/` (root:wheel 644). **Não testado em boot**
  (vale a partir do próximo). Relatórios de entrega do MiniMax copiados para `docs/tarefas/entregas/`.
- Fim do dia: trabalho continua na semana que vem. Pendrive não estava conectado (não sincronizado hoje).
- **Notebook "hibernou" e parou** (fim do dia): o `pmset -g log` não tem nenhum Sleep/Wake, então provavelmente foi
  a tela apagando sozinha (displaysleep 10 min) e não voltando, como a tela preta do boot. A pedido do usuário:
  `pmset -a sleep 0 displaysleep 0 disksleep 0 hibernatemode 0 standby 0 autopoweroff 0 powernap 0` e
  **`pmset -a disablesleep 1`** (nem a tampa faz dormir); `sleepimage` removido. Para reverter:
  `sudo pmset -a disablesleep 0 displaysleep 10`.
- **Brilho desligado até resolver a tela preta** (pedido do usuário): PNLF `Enabled=false` na ESP (versão com PNLF
  salva em `config.plist.com-pnlf-ficha002`); GLKFBPatch da ficha 002 **mantido** (sem PNLF o FB grava 0x056C056C →
  a rota grava FREQ1 = DUTY1 = 96000, 100%, igual ao comportamento anterior). Contorno `org.geminilake.telaboot`
  desativado de novo (plist em `/usr/local/libexec/desativados/`). Vale a partir do próximo boot.
  Para voltar ao brilho: PNLF `Enabled=true` (ou copiar `config.plist.com-pnlf-ficha002`) + reativar o contorno.
- **Teste: PNLF + Lilu/AppleALC RELEASE** (sem `-liludbg -alcdbg`; autorizado "pode fazer"; ESP backup
  `config.plist.antes-release`, DEBUG em `EFI/backup-kexts/*.kext.debug`, config do teste em
  `config.plist.com-release-pnlf`). Boot 17:16 (o desligamento travou de novo; forçado). **Tela preta igual** →
  o modo DEBUG não é a causa. Ciclo de tela aos 4,5 min trouxe a imagem.
  - Revertido (sem reiniciar ainda): config sem PNLF com `-liludbg -alcdbg` e Lilu/AppleALC DEBUG de volta.
  - Ainda a testar: boot com PNLF **sem `-v`** (única diferença restante de boot-args em relação ao Y13, além de
    `-glkfbpreempt`).
  - Correção do registro: no boot RELEASE + PNLF de 17:16 a imagem **apareceu sozinha** uns 3–4 min depois de ligar
    (antes do ciclo agendado para 4,5 min); o ciclo depois só a apagou e trouxe de volta. Junto com o boot A
    (imagem sozinha ~1 min depois), indica que a tela preta às vezes se resolve sozinha com atraso variável.
- **Boot 17:29 na config sem brilho (DEBUG, com som)**: tela apagou sozinha aos ~2 min e não voltou. Causa: o
  `pmset -a` anterior só valeu para a tomada; na **bateria** seguiam `displaysleep 2`, `sleep 1`, `hibernatemode 3`,
  `standby 1`, `autopoweroff 1`. Aplicado `pmset -b sleep 0 displaysleep 0 disksleep 0 hibernatemode 0 standby 0
  autopoweroff 0 powernap 0` (+ `sleepimage` removido); o ciclo de tela trouxe a imagem.
  - **Importante**: a tela não reacendeu de um apagar simples (displaysleep) **mesmo sem PNLF** → o "não reacende"
    é mais geral que o PNLF; mesma família da suspensão (no Y13: "l'écran ne se rallume pas").
  - Bateria neste boot: carga lida (3880/4000 mAh), mas `Amperage` fixo em −500 mA (também no boot RELEASE, que
    mostrava 4000/4000 fixo e "Battery Warning: Final"). Verificar na semana seguinte.
  - Carregador ligado (17:4x): macOS detecta "AC Power", `IsCharging = Yes`, `Amperage` +937 mA (Instant 1000),
    tensão subiu (8556 → 8638 mV). A corrente **é lida** (os −500 mA eram leitura real/aproximada na descarga). Aviso:
    `pmset` mostra 99% com 3800/4000 mAh (95%) — diferença pequena a olhar depois.
