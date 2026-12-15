# 001 — glkdiag: PSR, tabela de gama, amostra da imagem e despejo sob demanda

- Tipo: Comum (código de kernel, só leitura de registradores; risco de panic tratado nos critérios)
- Desenvolvedor: MiniMax M3 (OpenCode)
- Analista: Codex (revisão do diff, só leitura)
- Depende de: —
- Status: concluída (implementada pelo MiniMax M3, R1+R2; Codex: VEREDITO APROVADO; testada no notebook em 2026-12-15)
- Aprovada: 2026-12-15 "APROVA"
- Base do desenvolvedor: —
- Histórico: docs/tarefas/historico/001.md

## Estado
- Onde parou: ficha escrita, aguardando o "aprova" do usuário.
- Próximo passo: aprovação → ramo `ficha-001` no repositório `upstream/GLKFBPatch` → despacho para o MiniMax M3.
- Rodada: —

## Objetivo
A tela preta no boot (só com o SSDT-PNLF ligado) deixa o pipe varrendo, o plano ligado, o painel e a luz de fundo
acesos, com os registradores **iguais** aos de quando há imagem (`docs/SESSOES.md`, 15/12, boots de diagnóstico 3 e A).
O diagnóstico atual não grava o que pode diferenciar os dois casos. Esta ficha amplia o `glkdiag` do GLKFBPatch para
gravar: (1) os registradores de PSR (o painel em auto-refresh congelado num quadro preto); (2) a tabela de gama do
pipe A (uma tabela preta apaga a imagem com a luz acesa); (3) uma amostra de pixels da superfície exibida (a imagem
na memória está preta ou não?); e (4) um despejo **na hora que se pede**, para comparar tela preta e tela com imagem
no mesmo boot. É só diagnóstico: nenhum comportamento do vídeo muda.

## Escopo
- Inclui (só em `src/glkdiag.cpp`, `src/glkdiag.hpp` e documentação):
  1. **PSR** (transcoder EDP, base 0x6F800 no gen9 LP, como no i915 `BDW_EDP_PSR_BASE`): ler e gravar com nome
     EDP_PSR_CTL 0x6F800, EDP_PSR_AUX_CTL 0x6F810, EDP_PSR_STATUS 0x6F840, EDP_PSR_PERF_CNT 0x6F844,
     EDP_PSR_DEBUG 0x6F860, PSR2_CTL 0x6F900, PSR2_STATUS 0x6F940, EDP_PSR_IMR 0x64834, EDP_PSR_IIR 0x64838.
     Decodificar no texto: PSR habilitado (CTL bit 31), estado do status (STATUS bits 31:29, nomes como no i915:
     IDLE, SRDONACK, SRDENT, BUFOFF, BUFON, AUXACK, SRDOFFACK, SRDENT_ON), contador de entradas.
  2. **Gama do pipe A**: GAMMA_MODE_A 0x4A480 (decodificar o modo: 0 8 bits legado, 1 10 bits precisão, 2 12 bits,
     3 split; corrigido na R1 pelo Codex, conforme i915), PLANE_COLOR_CTL_1_A 0x701CC (bits de gama e CSC do plano), CSC_MODE_A 0x49028,
     PIPE_BOTTOM_COLOR_A 0x70034. Tabela legada: as 256 entradas de 0x4A000 (leitura direta). Tabela de precisão:
     ler todas as entradas por PREC_PAL_INDEX_A 0x4A400 / PREC_PAL_DATA_A 0x4A404 com auto-incremento
     (bit 15 do índice), **salvando o valor de PREC_PAL_INDEX_A antes e restaurando depois**. Resumo no texto:
     mínimo, máximo e as entradas 0, 1/4, 1/2, 3/4 e última; e a linha "GAMA PRETA" se todas as entradas valerem 0.
  3. **Amostra da superfície exibida**: a partir de PLANE_SURF_1_A, PLANE_STRIDE_1_A, PLANE_SIZE_1_A e do tiling de
     PLANE_CTL_1_A, ler 64 pixels espalhados (grade 8x8 na área visível), traduzindo **cada página** pela PTE da
     GGTT (função `pte()` que já existe) e mapeando só essa página (4 KB) com `kIOMapInhibitCache`. Para X-tiled,
     calcular o endereço do pixel dentro da tile (tile de 512 B x 8 linhas). Resumo: quantos pixels são 0x000000
     (pretos, ignorando o byte alto), média de R, G e B, e a linha "IMAGEM PRETA NA MEMORIA" se os 64 forem pretos.
     Página não presente na PTE (bit 0 = 0) ou fora da memória: pular o pixel e contar como "ilegível".
  4. **Despejo sob demanda**: só com `-glkfbdiag`, registrar a sysctl `debug.glkfb.dump` (inteiro, gravável só por
     root). Escrever um número N > 0 nela agenda (thread_call, nunca no contexto da sysctl) um despejo completo
     (o mesmo de uma etapa `DFull` mais os itens 1 a 3) em `/var/log/glkfb-<boot>-m<N>-regs.txt`. Ler a sysctl
     devolve quantos despejos manuais já foram feitos. Um despejo por vez: escrita durante outro despejo é ignorada
     com mensagem no log.
  5. Os itens 1 a 3 entram também nas etapas automáticas que já têm `DFull`.
  6. Documentação: `docs/boot-args.md` (ou seção nova em `docs/troubleshooting.md`) explica a sysctl e os campos
     novos; `README.md` só se citar o diagnóstico.
- Não inclui: nenhuma escrita em registrador de vídeo além de PREC_PAL_INDEX_A (salvo e restaurado); nenhuma
  transação AUX/DPCD; nenhuma mudança em patches A–G, no `GLKFBPatch.cpp` (salvo registrar/desregistrar a sysctl,
  se não couber no `glkdiag.cpp`), na aceleração ou no brilho; versão do plugin (fica 2.3.3; o Claude ajusta).

## Critérios de aceite
- [ ] Compila sem aviso novo com `./build.sh <Lilu 1.7.2 DEBUG.kext> <MacKernelSDK>` (o Claude roda no Mac M3).
- [ ] Sem `-glkfbdiag`: nenhuma sysctl registrada, nenhum arquivo novo, nenhuma leitura nova (conferido no notebook).
- [ ] Com `-glkfbdiag`: os arquivos `-regs.txt` das etapas `DFull` têm as seções PSR, GAMA e AMOSTRA, com os
      decodificados descritos no escopo.
- [ ] `sudo sysctl -w debug.glkfb.dump=1` grava `glkfb-<boot>-m1-regs.txt` em até 2 s; `sysctl debug.glkfb.dump` lê 1.
- [ ] Usuário comum (sem sudo) não consegue escrever na sysctl.
- [ ] Contra-teste: `sysctl -w debug.glkfb.dump=0` e valores negativos não geram despejo.
- [ ] Contra-teste: plano desligado (bit 31 de PLANE_CTL_1_A = 0) → AMOSTRA diz "plano desligado" e não lê memória.
- [ ] Contra-teste: PTE inválida → pixel contado como ilegível, sem panic.
- [ ] PREC_PAL_INDEX_A tem o mesmo valor antes e depois de cada despejo (gravado no próprio texto).
- [ ] 20 despejos manuais seguidos com a tela ligada: sem panic, sem piscar a imagem, sem mudança visível na cor.
- [ ] Ao descarregar/terminar (se o plugin tiver esse caminho), a sysctl é desregistrada.

Não há teste automatizado possível para código de kernel neste projeto: os critérios são conferidos pelo Claude no
notebook (Mojave 10.14, N4020), com autorização do usuário para cada boot. O MiniMax entrega código que compila e a
seção "Entrega" preenchida.

## Camadas de segurança
- Aplicadas: sysctl só gravável por root (CTLFLAG_RW + checagem de credencial/`suser`); nenhum dado do usuário nos
  arquivos além de pixels de amostra (64 valores) — a amostra fica em `/var/log`, como os `shot.bin` que já existem.
- Não aplicáveis: login, rede, dependências novas (nenhuma biblioteca nova).

## Dependências externas nos testes
- Nenhuma. Compilação: Lilu 1.7.2 DEBUG (`upstream/kexts-oficiais/x/Lilu-1.7.2-DEBUG/`) e MacKernelSDK
  (acidanthera, clonado pelo Claude).

## Muda junto com
- Onde o conceito já mora: `rd()`, `pte()`, `ensureMmio()`, `writeFile()`, `Text`, `doFull()`, `steps[]`,
  `thread_call` de `tick` em `src/glkdiag.cpp`. Reusar; não criar outro mapeamento de BAR0 nem outro escritor de
  arquivo.
- O que a ficha junta num lugar só: o cálculo de pitch/tiling/linhas que hoje se repete em `doShot`, `doPhysShot` e
  `doFull` vira uma função só, usada também pela amostra.

## Mudança de identidade
- Não se aplica.

## Arquivos de teste protegidos
- Nenhum (o repositório não tem testes automatizados do plugin).

## Créditos e licença
- GLKFBPatch é BSD-3-Clause, © 3CatSpam: manter o cabeçalho e a licença. O código do plugin está em francês
  (comentários e mensagens de log): seguir o mesmo idioma no código novo.

## Entrega (preenchida pelo desenvolvedor)
- Consultas de documentação:
- O que foi feito:
- Decisões tomadas:
- Pendências / limitações:
- Ataques notados e não cobertos:

## Rodadas
- R1: —

## Resultado (2026-12-15)
- Ramo `ficha-001` do GLKFBPatch: c0e61ee (implementação), bdf7bb4 (R1, 14 achados do Codex), 8017fb8 (R2, 3 itens).
  Revisões do Codex: 1ª CORRIGIR (14 achados, 5 ALTOS: trava de root invertida, ocupação recusando tudo, leitura
  tratada como escrita, nome `debug.glkfb_dump`, despejos sem exclusão); R1 10/14 fechados; R2 APROVADO.
- Erro da ficha corrigido na R1: modos de GAMMA_MODE (2 = 12 bits, 3 = split, conforme i915).
- Teste no notebook (PNLF + `-glkfbdiag`, boot 15:19): sysctl `debug.glkfb.dump` funcionou como root (m1, m2).
- Limitação vista no teste: a amostra lê a memória roubada (stolen, BDSM 0x7C000000) pelo endereço físico e o
  processador recebe 0xFF (o acesso da CPU à stolen é bloqueado). Para superfícies na stolen, ler pela abertura
  (BAR2), como faz o `shot`. Fica para uma ficha futura, se for preciso.
- Leitura do resultado: ver `docs/SESSOES.md` (correção do mesmo dia: m1 foi antes do WindowServer; a tela preta
  persiste com o vídeo configurado e só o PWM difere).
