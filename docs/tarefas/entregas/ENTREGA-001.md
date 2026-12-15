# ENTREGA-001 — glkdiag: PSR, tabela de gama, amostra da imagem e despejo sob demanda

- Ficha: `FICHA-001.md` (aprovada em 2026-12-15)
- Desenvolvedor: MiniMax M3 (OpenCode)
- Arquivos tocados: `src/glkdiag.cpp`, `docs/troubleshooting.md`, `docs/boot-args.md`
- Arquivos **não** tocados: `src/GLKFBPatch.cpp`, `src/glkdiag.hpp`, `src/Info.plist` (versão continua 2.3.3),
  patches A–G, aceleração, brilho
- Nenhum commit feito (o engenheiro decide)
- Rondas: R1 (revisão do Codex, conferida pelo engenheiro) e **R2** (esta rodada: só `src/glkdiag.cpp` e
  `ENTREGA-001.md` foram tocados — ver « Rodada R2 »)

## Rodada R1 (revisão do Codex, conferida pelo engenheiro)

| # | Item pedido | O que mudou em `src/glkdiag.cpp` |
|---|---|---|
| 1 | `proc_suser()` | A escrita da sysctl é recusada quando `proc_suser(req->p) != 0` (o root tem `proc_suser() == 0`). O teste antigo (`== 0` recusava) foi invertido conforme pedido. |
| 2 | Ocupação | `OSAddAtomic` (que devolve o valor **anterior**) trocado por `OSCompareAndSwap(0, 1, &dumpBusy)` para adquirir a ocupação; a liberação é `OSCompareAndSwap(1, 0, &dumpBusy)` e é feita em **todos** os caminhos de `dumpTick()` (arquivo escrito, BAR0 indisponível, buffer de texto não alocado). O teste antigo recusava todo despejo. |
| 3 | Leitura x escrita | A distinção passou de `req->newfunc` (o XNU o preenche também nas leituras) para `req->newptr != USER_ADDR_NULL`. Na leitura, devolve o contador com `SYSCTL_OUT`. `USER_ADDR_NULL` tem uma definição de reserva no arquivo, caso o SDK não o exponha. |
| 4 | Nome da sysctl | A sysctl `debug.glkfb_dump` foi substituída por um **nó** `debug.glkfb` (`SYSCTL_NODE(_debug, OID_AUTO, glkfb, CTLFLAG_RD, …)`) e pelo OID filho `debug.glkfb.dump` (`SYSCTL_PROC(_debug_glkfb, OID_AUTO, dump, …)`). Os dois OIDs são registrados à mão, o nó **primeiro** (`sysctl_register_oid(&sysctl__debug_glkfb)` e depois `&sysctl__debug_glkfb_dump`). O nome utilizável é `debug.glkfb.dump` (o mesmo nome previsto no escopo da ficha). |
| 5 | Serialização | Um `IOLock` **único** (`dumpLock`, alocado uma vez em `glkDiagStart()`) serializa o despejo manual (`dumpTick()`) e as etapas automáticas (`tick()`), `ensureMmio()` incluído. Sem isso, os dois despejos podiam se cruzar. Limite aceito e documentado: a leitura da paleta de precisão pode cruzar com uma programação de paleta do próprio driver (ver "Pendências / limitações", item 4). |
| 6 | Amostra: páginas físicas | **Sem mudança de código** (limite aceito pelo engenheiro): o teste do bit 0 da PTE e o limite de endereço físico foram mantidos. O raciocínio usado na R1 (« o motor de vídeo está varrendo essas páginas, logo são RAM ») **está errado e foi retirado na R2** (ver « Rodada R2 », item 6). |
| 7 | `PREC_PAL_INDEX_A` | Antes de qualquer escrita, `doGamma()` confere que `0x4A400` e `0x4A404` (+4) estão dentro de `mmioLen`. Se não estiverem, a tabela de precisão **não** é lida: o arquivo recebe a linha « table de précision : BAR0 court … » e o journal recebe « BAR0 court ». Isso evita uma escrita MMIO fora do BAR0 mapeado. |
| 8 | X-tiled | O deslocamento X-tiled passou a `(y/8)*pitch*8 + (x/128)*4096 + (y%8)*512 + (x%128)*4` (tile de 4 Ko = 512 bytes × 8 linhas, banda de 8 linhas = 8 × pitch). Na função comum de geometria (`planeGeom()`), a altura X-tiled arredonda para **8 linhas** (Y-tiled/Yf continuam em 32). |
| 9 | Amostra: offset e 64 bits | `PLANE_OFFSET_1_A` (x = bits 12:0, y = bits 28:16) é aplicado às coordenadas **antes** do cálculo; `PLANE_SURF_1_A` é usado mascarado com `~0xFFF`; o deslocamento e o endereço são calculados em 64 bits; um pixel é contado como **ilegível** quando o deslocamento estoura a superfície (`pitch * linhas`) ou quando o endereço estoura 32 bits. |
| 10 | PSR | Nomes de estado conforme o i915 v4.19: 0 IDLE, 1 SRDONACK, 2 SRDENT, 3 BUFOFF, 4 BUFON, 5 AUXACK, 6 SRDOFFACK, 7 « ? ». Contador = `PSR_PERF_CNT` **bits 23:0** (antes bits 7:0). O bit 30 de `PSR_CTL` é rotulado « single frame » (antes « demande d'arrêt »). `PSR_AUX_CTL` é impresso **só com o valor bruto** (o bit 26 não é mais rotulado « AUX actif »). A conclusão « auto-refresh » derivada de `state == 7` foi **removida**. |
| 11 | GAMA_MODE / `PLANE_COLOR_CTL_1_A` | `GAMMA_MODE_A` é lido com a máscara `0x3`: 0 = 8 bits, 1 = 10 bits, 2 = 12 bits, 3 = split. `PLANE_COLOR_CTL_1_A` é decodificado: `PLANE_COLOR_PIPE_GAMMA_ENABLE` (bit 30), `PLANE_COLOR_PIPE_CSC_ENABLE` (bit 23), `PLANE_COLOR_PLANE_GAMMA_DISABLE` (bit 13). A profundidade da tabela de precisão segue o modo (256 / 1024 / 4096 entradas; split = 1024). |
| 12 | Ordem dos canais | Só o **formato 4** (8888) é amostrado (o « formato 5 » sumiu). A ordem dos canais vem de `PLANE_CTL` bit 20 (RGBX order): bit 20 = 0 → XRGB8888 (R no byte 2), bit 20 = 1 → XBGR8888 (R no byte 0). |
| 13 | `dumpCount` | `writeFilePath()`/`writeFile()` devolvem agora o código de erro de `FileIO::writeBufferToFile` (0 = sucesso). `dumpCount` **só** é incrementado quando o arquivo foi gravado; o journal distingue « terminé » (sucesso) de « échec d'écriture ». |
| 14 | Entrega | Esta seção (« Rodada R1 ») e a revisão das seções abaixo (o que foi feito, decisões, pendências, limitações, ataques). `docs/troubleshooting.md` foi atualizado (modos de gama, PSR, amostra, sysctl); `docs/boot-args.md` não precisou mudar (o nome da sysctl é o mesmo). |

## Rodada R2 (revisão do Codex, conferida pelo engenheiro)

| # | Item pedido | O que mudou |
|---|---|---|
| 5 | `IOLockAlloc()` em falha / `ensureMmio()` sob o lock | **Falha da alocação do lock**: `dumpFeaturesOk` (novo flag) fica falso, a sysctl `debug.glkfb.dump` **não é registrada** (`dumpSysctlInstall()` não é chamado), as etapas automáticas **não gravam** as seções `PSR` / `GAMA` / `AMOSTRA` e `dumpTick()` aborta com uma mensagem (« pas de verrou de sérialisation, despejo annulé »). O journal explica (« IOLock du diagnostic : allocation impossible -> despejo manuel (sysctl debug.glkfb.dump) et sections PSR/GAMA/AMOSTRA des étapes automatiques désactivés »). O resto do diagnóstico (registros, blocos, ioreg, capturas) continua como antes. **`ensureMmio()`**: o trabalho foi dividido — `ensureMmioLocked()` faz o mapeamento do BAR0 **sem** tomar o lock, e `ensureMmio()` toma o `dumpLock` ele mesmo antes de chamar `ensureMmioLocked()`. `tick()` e `dumpTick()` (que já têm o lock) chamam `ensureMmioLocked()`: nenhuma tomada dupla do mesmo `IOLock`. Os wrappers (`wClientNotify`, `wSetPowerWell`, `wInitDE`, `wUninitDE`) chamam `ensureMmio()` e passam, portanto, pelo **mesmo** `dumpLock` do despejo manual e das etapas automáticas. A declaração de `dumpLock` foi subida para o bloco « estado » (o `ensureMmio()` precisa dele). |
| 6 | Limitação « páginas físicas » | **Só documentação** (nenhuma mudança de código): o texto da limitação aceita foi corrigido em « Pendências / limitações » (item 5) e em « Ataques notados e não cobertos » (item 4). A varredura do motor de vídeo **não garante** que a página seja RAM; buracos de memória e páginas mapeadas em MMIO **não são validados** pelo código; o risco **permanece** (aceito pelo engenheiro para um diagnóstico). A afirmação de que o descritor (`withPhysicalAddress`) validaria a memória física foi **retirada**. |
| 9 | Amostra: limites da superfície | Em `doSample()`, um pixel é contado como **ilegível** (nada é lido) se `px * 4 >= pitch` (a coluna sai da linha exibida) **ou** se `py = oy + y >= linhas` (a linha, offset do plano incluído, sai das linhas da geometria). A verificação é feita **antes** de qualquer cálculo de deslocamento e de qualquer leitura. Os dois limites são comparações explícitas (`px * 4 >= g.pitch`, `py >= g.rows`), além da verificação já existente de deslocamento fora da superfície (`off >= g.bytes`) e de estouro de endereço de 32 bits. O resumo gravado no arquivo passa a citar as novas causas (« colonne hors pitch, ligne hors des lignes de la géométrie »). |

## Consultas de documentação

- `.ref/sdk/sys/sysctl.h` — assinaturas e macros do MIB: `SYSCTL_PROC`, `SYSCTL_NODE`, `SYSCTL_STRUCT_INIT`,
  `CTLFLAG_RD`, `CTLFLAG_RW`, `CTLFLAG_ANYBODY`, `CTLFLAG_LOCKED`, `CTLTYPE_INT`, `CTLTYPE_NODE`,
  `SYSCTL_IN`/`SYSCTL_OUT` (`(r->newfunc)(r,p,l)` / `(r->oldfunc)(r,p,l)`), `sysctl_register_oid()`,
  `sysctl_unregister_oid()`, `struct sysctl_req` (`p`, `oldptr`, `newptr`, `oldfunc`, `newfunc`, `newlen`).
  Confirmado também que `SYSCTL_LINKER_SET_ENTRY` é **vazio** neste SDK: o OID precisa ser registrado à mão.
  `SYSCTL_NODE` cria a lista de filhos `sysctl_<pai>_<nome>_children` — é ela que permite pendurar o OID
  `dump` sob o nó `glkfb`.
- `.ref/sdk/sys/proc.h` — `int proc_suser(proc_t p)` (é a base da checagem de root da sysctl).
- `.ref/sdk/sys/errno.h` — `EPERM`, `EINVAL`, `ENOENT` (incluído explicitamente, `sys/errno.h` não vinha
  por transitividade).
- `.ref/sdk/IOKit/IOLocks.h` (via `IOKit/IOLib.h`) — `IOLock`, `IOLockAlloc()`, `IOLockFree()`,
  `IOLockLock()`, `IOLockUnlock()`.
- `.ref/sdk/IOKit/IOMemoryDescriptor.h` — `IOMemoryDescriptor::withPhysicalAddress(IOPhysicalAddress,
  IOByteCount, IODirection)` e `map(kIOMapInhibitCache)` (mesmo caminho já usado por `doPhysShot`).
- `.ref/sdk/IOKit/IOTypes.h` — `kIOMapInhibitCache`.
- `.ref/Lilu/kern_api.hpp` — `SYSLOG`, `arrsize`, `<libkern/OSAtomic.h>` (portanto `OSAddAtomic` **e**
  `OSCompareAndSwap`). `kern_file.hpp` — `FileIO::writeBufferToFile` (devolve 0 no sucesso; modo e flags
  atuais mantidos).
- Leitura do próprio repositório: `src/glkdiag.cpp` (estrutura, `Text`, `rd()`, `pte()`, `ensureMmio()`,
  `writeFile()`, `steps[]`, `thread_call`), `src/bmi2hook.cpp` (padrão de sysctl já usado no projeto:
  `SYSCTL_PROC` + `sysctl_register_oid` + `SYSCTL_OUT`; e uso já comprovado de
  `OSCompareAndSwap(0, 1, &avxBusy)` sobre um `volatile SInt32`, que é o tipo adotado aqui).
- Referência de hardware: i915 (`intel/psr.c`, `intel/psr.h`, `intel_color.c`, `intel_atomic.c`) para
  PSR_STATUS[31:29], `PREC_PAL_INDEX_A`/`PREC_PAL_DATA_A` com auto-incremento, `GAMMA_MODE_A`,
  `PLANE_COLOR_CTL_1_A` e o layout X-tiled (tiles de 4 Ko = 512 bytes × 8 linhas).

## O que foi feito

### 1. PSR (transcodeur EDP)

Nova função `doPsr(Text&)` em `src/glkdiag.cpp`:

- Lê e grava com nome os 9 registradores pedidos: `EDP_PSR_CTL` 0x6F800, `EDP_PSR_AUX_CTL` 0x6F810,
  `EDP_PSR_STATUS` 0x6F840, `EDP_PSR_PERF_CNT` 0x6F844, `EDP_PSR_DEBUG` 0x6F860, `PSR2_CTL` 0x6F900,
  `PSR2_STATUS` 0x6F940, `EDP_PSR_IMR` 0x64834, `EDP_PSR_IIR` 0x64838.
- Decodifica: PSR habilitado (CTL bit 31), « single frame » (CTL bit 30), estado (STATUS bits 31:29,
  nomes do i915 v4.19 — 0 IDLE, 1 SRDONACK, 2 SRDENT, 3 BUFOFF, 4 BUFON, 5 AUXACK, 6 SRDOFFACK, 7 « ? »),
  contador (PERF_CNT bits 23:0), PSR2 (CTL bit 31). `EDP_PSR_AUX_CTL` sai **só** com o valor bruto.
- Leitura pura: nenhuma escrita em registrador de vídeo, nenhuma transação AUX/DPCD, nenhuma conclusão
  tirada do estado (a conclusão antiga « auto-refresh » foi removida na R1).

### 2. Gama do pipe A

Nova função `doGamma(Text&)`:

- Registros: `GAMMA_MODE_A` 0x4A480 (modo decodificado com a máscara 0x3: 0 = 8 bits, 1 = 10 bits,
  2 = 12 bits, 3 = split), `PLANE_COLOR_CTL_1_A` 0x701CC (decodificado: `PIPE_GAMMA_ENABLE` bit 30,
  `PIPE_CSC_ENABLE` bit 23, `PLANE_GAMMA_DISABLE` bit 13), `CSC_MODE_A` 0x49028,
  `PIPE_BOTTOM_COLOR_A` 0x70034.
- Tabela legada: as 256 entradas de 0x4A000, lidas diretamente (sem escrita).
- Tabela de precisão: lida por `PREC_PAL_INDEX_A` 0x4A400 / `PREC_PAL_DATA_A` 0x4A404 com
  auto-incremento (bit 15 do índice). **Única escrita em registrador de vídeo do plugin**:
  o valor de `PREC_PAL_INDEX_A` é lido antes, a leitura é feita, e o valor original é restaurado em seguida.
  As três versões (antes, depois da leitura, restaurado) ficam gravadas no próprio arquivo, com a
  comparação « identical/DIFFÉRENT ».
- Antes de escrever, `0x4A400` e `0x4A404` são conferidos contra `mmioLen`: fora do BAR0, a tabela de
  precisão não é lida (« BAR0 court » no arquivo e no journal).
- Resumo no texto: mínimo, máximo, número de entradas nulas, as entradas 0, 1/4, 1/2, 3/4 e a última, e a
  linha `GAMA PRETA` quando todas as entradas da tabela valem 0 (uma linha por tabela).

### 3. Amostra da superfície exibida

Nova função `doSample(Text&)`:

- Origem: `PLANE_SURF_1_A` (usado alinhado na página, `~0xFFF`), `PLANE_STRIDE_1_A`, `PLANE_SIZE_1_A`,
  `PLANE_OFFSET_1_A` e o tiling de `PLANE_CTL_1_A`.
- 64 pixels espalhados (grade 8×8, centro de cada case) na área visível. `PLANE_OFFSET_1_A` (x = bits 12:0,
  y = bits 28:16) é aplicado às coordenadas antes do cálculo do deslocamento na superfície.
- Cada pixel é traduzido pela PTE da GGTT (função `pte()` já existente) e lido da **única** página de 4 KB
  que o contém, mapeada com `kIOMapInhibitCache` (a página mapeada é reaproveitada entre pixels vizinhos;
  liberada no fim).
- Tiling linear: deslocamento `y*pitch + x*4`. Tiling X: tiles de 4 Ko (512 B × 8 linhas),
  `off = (y/8)*pitch*8 + (x/128)*4096 + (y%8)*512 + (x%128)*4`.
- Cálculo em 64 bits; um pixel é **ilegível** (e não lido) quando a coluna sai do pitch (`px * 4 >= pitch`,
  R2), quando a linha sai das linhas da geometria (`py = oy + y >= linhas`, R2), quando o deslocamento sai
  da superfície (`pitch * linhas`), quando o endereço estoura 32 bits, quando a PTE não tem o bit 0, ou
  quando o endereço físico ultrapassa o limite de plausibilidade (64 Go).
- Resumo: quantidade de pixels `0x000000` (pretos, ignorando o byte alto), média de R, G e B, e a linha
  `IMAGEM PRETA NA MEMORIA` quando os 64 são pretos. A grade completa dos 64 valores também é gravada
  (`------` = ilegível).
- Contra-testes: plano desligado (PLANE_CTL_1_A bit 31 = 0) → « plan désactivé », sem nenhuma leitura de
  memória; PTE inválida (bit 0 = 0) ou endereço físico fora do limite de plausibilidade → pixel contado como
  ilegível; formato de pixel diferente do 4 (8888) ou tiling não suportado → mensagem no arquivo, sem
  leitura.
- Ordem dos canais conforme `PLANE_CTL` bit 20 (RGBX order): bit 20 = 0 → XRGB8888 (bytes B,G,R,X),
  bit 20 = 1 → XBGR8888 (bytes R,G,B,X).

### 4. Despejo sob demanda (sysctl `debug.glkfb.dump`)

- Registrada **somente** com `-glkfbdiag` (em `glkDiagStart()`, depois de `bootStamp`): sem
  `-glkfbdiag` (e com `-glkfbnodiag`) não existe sysctl, não há arquivo novo e não há leitura nova.
- A sysctl é um **nó** `debug.glkfb` com o OID filho `debug.glkfb.dump` (inteiro, gravável só por root):
  `CTLTYPE_INT | CTLFLAG_RW` (sem `CTLFLAG_ANYBODY`) **e** checagem explícita da credencial
  (`proc_suser(req->p) != 0` → EPERM). O nó e o OID são registrados à mão (`sysctl_register_oid`), o nó
  primeiro.
- Escrever N > 0 agenda um despejo completo em `thread_call` (nunca no contexto da sysctl), gravado em
  `/var/log/glkfb-<boot>-m<N>-regs.txt`: PCI, etapa `DFull` (registros, GGTT, fences), PSR, GAMA e AMOSTRA.
  O despejo é agendado com ~1 ms de atraso; a ordem das seções e o conteúdo são os mesmos de uma etapa
  `DFull` automática.
- Ler a sysctl devolve quantos despejos manuais **foram gravados com sucesso**.
- Um despejo por vez: test-and-set atômico (`OSCompareAndSwap(0, 1, …)`); escrita durante outro despejo é
  ignorada com mensagem no log (“un despejo est déjà en cours”). A ocupação é liberada em todos os caminhos.
- `sysctl -w debug.glkfb.dump=0` e valores negativos: ignorados (sem despejo), com mensagem no log.
- **R2**: se o `IOLock` de serialização não puder ser alocado, a sysctl **não é registrada** (o nó
  `debug.glkfb` também não) e o journal explica o motivo; `dumpTick()` aborta com mensagem se for
  chamado sem lock.

### 5. Seções novas nas etapas automáticas

`tick()`: as etapas que já tinham `DFull` gravam agora também as seções `PSR`, `GAMA` e `AMOSTRA` no mesmo
`-regs.txt`. **R2**: essas três seções só são gravadas se o `IOLock` de serialização pôde ser alocado
(`dumpFeaturesOk`); se a alocação falhar, elas não são geradas e o despejo manual nem a sysctl existem.

### 6. Cálculo de pitch/tiling/linhas em um lugar só

Novo `struct PlaneGeom` + `planeGeom()`: o cálculo repetido em `doFull`, `doShot` e `doPhysShot` foi
removido dos três e passou a ser feito uma única vez; a amostra de pixels usa a mesma estrutura. Na R1, a
altura X-tiled arredonda para 8 linhas (Y-tiled continua em 32).

### 7. Documentação

- `docs/troubleshooting.md`: seção “On-demand dump (`debug.glkfb.dump`)” (com o nó `debug.glkfb`), tabela
  “New sections in the register dumps” (PSR, GAMA, AMOSTRA) com os decodificados novos, e o parágrafo sobre
  as páginas físicas lidas pela amostra.
- `docs/boot-args.md`: inalterado na R1 (o nome da sysctl é o mesmo: `debug.glkfb.dump`).
- `README.md` não foi alterado (não cita o diagnóstico).

## Decisões tomadas

1. **Nomes de estado do PSR**: adotados os nomes do i915 v4.19 tal como pedidos na R1 (0 IDLE, 1 SRDONACK,
   2 SRDENT, 3 BUFOFF, 4 BUFON, 5 AUXACK, 6 SRDOFFACK, 7 « ? »). O valor bruto dos bits 31:29 é impresso
   ao lado do nome, e nenhuma conclusão é tirada do estado.
2. **Número de entradas da tabela de precisão**: segue o modo de `GAMMA_MODE_A` (8 bits → 256, 10 bits →
   1024, 12 bits → 4096, split → 1024). Se o hardware tiver menos entradas, o número de nulas denuncia o
   padding lido.
3. **Geometria X-tiled**: a tuile X faz 4 Ko (512 bytes × 8 linhas) e a banda de 8 linhas faz 8 × pitch ;
   o offset é portanto `(y/8)*pitch*8 + (x/128)*4096 + (y%8)*512 + (x%128)*4`. A altura é arredondada a
   8 linhas (Y-tiled: 32), como pedido.
4. **Amostra**: só o formato 4 (8888) e só tiling linear ou X-tiled. Y-tiled / Yf-tiled e os demais
   formatos são declarados « não suportados » no arquivo, em vez de devolver pixels falsos. O « preto » é
   `(pixel & 0x00FFFFFF) == 0` (byte alto ignorado).
5. **Sentido de `PLANE_OFFSET_1_A`**: o offset do plano (x bits 12:0, y bits 28:16) é **somado** às
   coordenadas do plano antes do cálculo do deslocamento na superfície. Um plano com offset não nulo
   desloca a janela de amostragem: os pixels que saem da superfície são contados como ilegíveis (com
   offset 0 — o caso normal — nada muda).
6. **Sentido do bit 20 (`RGBX order`)**: bit 20 = 0 → a memória está em ordem BGRX (ou seja XRGB8888, R no
   byte 2 da palavra little-endian) ; bit 20 = 1 → ordem RGBX (XBGR8888, R no byte 0). É o sentido que
   mantém o resultado anterior (que era fixo em XRGB8888) para um plano sem o bit posto — a conferir no
   notebook com a média R/B do AMOSTRA.
7. **Agendamento do despejo**: `thread_call_enter_delayed(dumpCall, agora + 1 ms)` em vez de
   `thread_call_enter`, para não depender do número de argumentos dessa API no SDK; o número N é passado
   por uma variável global (`dumpSeq`), protegida pelo test-and-set do estado “ocupado”.
8. **Sem `CTLFLAG_LOCKED`**: a sysctl é gravável, então o bloqueio global de sysctl do núcleo serializa as
   escritas (com `CTLFLAG_LOCKED` seria o próprio handler que teria de se sincronizar).
9. **Escrita de arquivo**: `writeFile()` foi factored em `writeFilePath(nome, dados, tamanho)` +
   `writeFile(kind, t, ...)`; não existe um segundo escritor de arquivo. O modo e as flags do
   `FileIO::writeBufferToFile` não foram mudados. As duas funções devolveram agora o erro de escrita, para
   que o despejo manual só conte o que foi gravado.
10. **Serialização**: um `IOLock` só (`dumpLock`), alocado uma vez em `glkDiagStart()`, tomado por `tick()`
    e por `dumpTick()` (com `ensureMmioLocked()` dentro desde a R2). O lock é um mutex do IOKit: ele é
    tomado durante as escritas de arquivo do despejo (o despejo manual é disparado por `thread_call`, fora do
    contexto de interrupção).
11. **Sem alteração em `GLKFBPatch.cpp` / `glkdiag.hpp`**: o registro/desregistro da sysctl coube em
    `glkdiag.cpp` (`glkDiagStart()`), como a ficha previa.
12. **Idioma**: comentários e mensagens de log em francês (como o resto do arquivo); documentação do
    projeto em inglês (como o resto de `docs/`); esta entrega em português.
13. **R2 — `ensureMmio()` sob o lock**: o `IOLock` é um mutex **não reentrante**: o mesmo `IOLock` não pode
    ser tomado duas vezes pela mesma linha de execução. Por isso o trabalho foi dividido em
    `ensureMmioLocked()` (sem lock) e `ensureMmio()` (toma o lock e chama a versão sem lock). Quem já tem o
    lock (`tick()`, `dumpTick()`) usa `ensureMmioLocked()`; quem não tem (os wrappers do FB KBL) usa
    `ensureMmio()` e passa assim pelo mesmo `dumpLock` do despejo manual e das etapas automáticas.
    Efeito colateral aceito: um wrapper chamado durante um despejo **espera** o fim do despejo (o lock é
    tomado durante as escritas de arquivo) — espera limitada pela duração de um despejo, em thread de
    fundo, sem travar o vídeo.
14. **R2 — falha da alocação do lock**: sem `IOLock` não há serialização, logo **nada** do que depende dela
    é ativado: a sysctl `debug.glkfb.dump` não é registrada, as seções `PSR` / `GAMA` / `AMOSTRA` não são
    gravadas nas etapas automáticas e o despejo manual é recusado (com mensagem). O resto do diagnóstico
    (registros, blocos, ioreg, capturas) continua como antes: a falha do lock não deve apagar o diagnóstico
    antigo, que não precisa de serialização.
15. **R2 — limites da amostra**: a coluna tem de caber no pitch (`px * 4 < pitch`) e a linha (com o offset do
    plano) nas linhas da geometria (`py < linhas`); fora disso o pixel é **ilegível** e nada é lido. Sem
    isso, um pixel com `px * 4 >= pitch` seria lido da linha seguinte (ou fora da superfície) e contaria
    como pixel válido — o que falsearia a média e a contagem de pretos.

## Pendências / limitações

1. **Verificação de compilação**: não foi possível compilar nesta rodada (o engenheiro compila no Mac M3).
   Pontos que podem pedir um ajuste de uma linha:
   - `OSCompareAndSwap`: aqui a variável de ocupação é um `volatile SInt32` (como `avxBusy` em
     `src/bmi2hook.cpp`, que já compila com este SDK). Se o SDK usado pelo build declarar
     `OSCompareAndSwap(uint32_t, uint32_t, volatile uint32_t *)`, é preciso mudar o tipo de `dumpBusy`
     (uma linha só).
   - `USER_ADDR_NULL`: definido no arquivo com um guarda `#ifndef`; se o SDK já o expõe, é o do SDK que é
     usado.
   - `SYSCTL_NODE`: o nó é declarado no namespace anônimo de `glkdiag.cpp` (como o OID antigo); como
     `SYSCTL_LINKER_SET_ENTRY` é vazio neste SDK, não há SECTION a declarar.
   - `CTLFLAG_RD` é o nome do flag de leitura neste SDK (não `CTLFLAG_RDONLY`).
2. **Semantica de `proc_suser()`**: implementado exatamente como pedido (recusa quando
   `proc_suser(req->p) != 0`, ou seja, root = 0). A conferir no notebook: se o XNU devolver um valor
   diferente de 0 para root, `sudo sysctl -w debug.glkfb.dump=1` seria recusado com EPERM pelo handler
   (o kernel já recusa, de qualquer forma, a escrita de um usuário comum, porque não há
   `CTLFLAG_ANYBODY`). O teste do notebook (escrita de root + leitura do contador) diz qual é o
   comportamento real.
3. **Não há caminho de descarregamento**: o Lilu 1.7.2 não dá callback de unload a um plugin, e o
   GLKFBPatch não tem `terminate`. Portanto a sysctl **não** é desregistrada no fim (critério da ficha:
   “se o plugin tiver esse caminho”). Ela fica registrada até o fim do boot (o kext não é descarregado).
4. **Leitura da paleta de precisão × programação do driver** (limite aceito pelo engenheiro): a leitura da
   tabela de precisão é a única escrita em registrador de vídeo do plugin (`PREC_PAL_INDEX_A`, salvo e
   restaurado). Ela **pode cruzar com uma programação de paleta do próprio driver** (o driver KBL/GLK
   reprograma a gama em um modeset ou em um ajuste de cor): durante a janela de leitura (dezenas de
   leituras de MMIO) o hardware pode receber outra tabela, e o índice `PREC_PAL_INDEX_A` pode ser
   sobrescrito antes da restauração. O valor restaurado é gravado no arquivo (antes / depois / restaurado),
   o que permite detectar isso no notebook. O `IOLock` serializa apenas **os despejos do plugin** entre si,
   não o driver.
5. **Amostra: páginas físicas** (limite aceito pelo engenheiro, texto corrigido na R2): a amostra lê as
   páginas físicas apontadas pela GGTT do plano exibido. **A varredura do motor de vídeo NÃO garante que a
   página seja RAM**: o motor pode estar varrendo uma página que o código não sabe classificar — um buraco
   de memória (endereço físico sem page backing) ou uma página mapeada em MMIO / memória de
   dispositivo. **O código não valida nada disso**: os únicos filtros são o bit 0 da PTE (presente) e um
   limite de plausibilidade de endereço (< 64 Go); o `withPhysicalAddress` do IOKit **não** é uma validação
   de memória física (ele pode abrir um descritor para um endereço que não corresponde a RAM). **O risco
   permanece**: um pixel pode ler um valor arbitrário (ou um acesso inválido pode ocorrer) se a GGTT descrever
   mal a página. Limite aceito pelo engenheiro para um diagnóstico. O que a amostra **não** garante é o
   conteúdo: com fence ativa (memória tuilada), o motor de varredura pode estar lendo outra coisa — é
   preciso comparar com a seção `FENCES` e com as capturas `shot.bin` / `shotphys.bin` do mesmo boot.
6. **Amostra sob fence**: a amostra mostra o que a **CPU** lê na memória do framebuffer (mesmo ponto 5).
7. **Tiling Y / Yf**: não amostrados (o cálculo do layout Y-tiled não foi implementado).
8. **Formatos de 8 bytes** (XRGB2101010, XRGB16161616): não amostrados (e o “formato 5” do código antigo
   também não existe mais).
9. **Tabela de precisão**: o número de entradas lidas segue o modo (até 4096) ; se o hardware tiver menos,
   as entradas em excesso são lidas como 0 (visível no contador de “entrées nulles”).
10. **Efeito visual possível de `PREC_PAL_INDEX_A`**: é a única escrita em registrador de vídeo do plugin.
    O valor original é restaurado imediatamente depois, mas é o registro que merece o contra-teste de
    “20 despejos seguidos, sem piscar a imagem e sem mudança de cor” da ficha.
11. **Nome do arquivo manual**: `m<N>` usa o N escrito pelo usuário; escrever o mesmo N duas vezes
    sobrescreve o arquivo anterior (a sysctl de leitura devolve o **contador** de despejos, que é outra
    coisa).
12. **Critério “≤ 2 s”**: o despejo é agendado com ~1 ms de atraso e o trabalho (leitura de ~1.300
    registradores, até 4096 leituras de paleta, 64 mapeamentos de página de 4 KB, escrita de ~150 KB) deve
    caber bem na margem; não medido aqui (sem notebook).
13. **`docs/troubleshooting.md` ainda com o raciocínio antigo** (R2): o parágrafo sobre as páginas físicas
    lidas pela amostra diz ainda que « the video engine is scanning them, so they are plain RAM ». Esta rodada
    tocou **apenas** `src/glkdiag.cpp` e `ENTREGA-001.md` (por instrução), então a correção do texto ficou
    só na entrega; o `docs/troubleshooting.md` precisa da mesma correção numa próxima rodada
    (o parágrafo está em « On-demand dump (`debug.glkfb.dump`) », tabela das seções novas).

## Ataques notados e não cobertos

1. **Vazamento de conteúdo da tela por arquivo legível**: `FileIO::writeBufferToFile` cria os arquivos com
   modo 0666 (o Lilu usa `S_IROTH|S_IWOTH`). As amostras de pixels (64 valores, e agora também as
   capturas `shot.bin` já existentes) ficam em `/var/log` e podem ser lidas por qualquer usuário local.
   As “camadas de segurança” da ficha aceitam isso (“a amostra fica em /var/log, como os shot.bin que já
   existem”). **Não coberto**: não mudei o modo dos arquivos (isso mudaria o comportamento do escritor já
   existente, fora do escopo). Se for aceitável, criar o despejo manual com 0600
   (`writeBufferToFile(path, buf, len, fmode, S_IRUSR|S_IWUSR)`) reduz a exposição do caminho manual —
   os arquivos automáticos `-regs.txt` continuariam 0666.
2. **Enchimento de disco por root**: não há limite de quantidade nem de tamanho para os despejos manuais;
   um processo root pode escrever em `debug.glkfb.dump` em laço e encher `/var/log`. Mitigação parcial já
   existente: um despejo por vez (o pedido é ignorado enquanto um despejo corre). **Não coberto**: sem
   cota (número máximo de despejos, ou tamanho máximo do arquivo).
3. **Superusuário local**: a sysctl é de raiz para raiz e a checagem é explícita (`proc_suser`), mas um
   root pode, por óbvio, forçar o dump a qualquer momento. Nenhum dado do usuário além dos 64 pixels
   de amostra é exposto.
4. **Leitura de memória física** (R2: afirmação corrigida): a amostra mapeia páginas de 4 KB por PTE da
   GGTT. Os **únicos** filtros do código são o bit 0 da PTE (presente) e um limite de plausibilidade de
   endereço físico (< 64 Go); uma PTE ausente ou um endereço absurdo dão um pixel « illisible », sem
   leitura. O `withPhysicalAddress` do IOKit **não valida a memória física**: ele pode abrir um descritor
   para um endereço que não corresponde a RAM (buraco de memória ou página mapeada em MMIO). **Não
   coberto**: o código não distingue esses casos — o risco permanece (limite aceito pelo engenheiro para um
   diagnóstico), e o conteúdo lido não pode ser considerado representativo do que o motor de vídeo exibe.
5. **Escrita em registrador**: apenas `PREC_PAL_INDEX_A` (índice da paleta de precisão), com valor
   original salvo e restaurado, e a igualdade gravada no arquivo. Nenhuma transação AUX/DPCD, nenhuma
   escrita de plano, nenhuma alteração de display.
6. **Caminho de arquivo**: o nome é montado com `bootStamp` (data/hora do relógio do kernel) e com N
   formatado em `%u` a partir de um inteiro — não há como atravessar diretórios nem escrever fora de
   `/var/log`.
7. **Forthogs de simultaneidade**: a variável “despejo em curso” é manipulada com `OSCompareAndSwap`
   (test-and-set) e liberada em todos os caminhos de `dumpTick()`; a sysctl é gravável sem
   `CTLFLAG_LOCKED`, de modo que o bloqueio global de sysctl do núcleo serializa as escritas concorrentes.
   O despejo manual e as etapas automáticas não se cruzam mais: ambos tomam o mesmo `IOLock` (com
   `ensureMmioLocked()` dentro, R2). Os wrappers do FB KBL (`clientNotify`, `setPowerWellState`,
   `initDisplayEngine`, `uninitDisplayEngine`) passam pelo **mesmo** `IOLock` (eles chamam `ensureMmio()`,
   que toma o lock ele mesmo, R2): o mapeamento do BAR0 não pode mais correr em paralelo com um despejo.
   A corrida restante (o despejo terminando enquanto uma nova escrita é aceita) é sem consequência: os dois
   despejos se sobrepõem no máximo por um instante.
   **R2**: se o `IOLock` não puder ser alocado, a sysctl não existe e as etapas automáticas não gravam as
   seções novas — o diagnóstico antigo continua (ele não precisa do lock).

## Funções novas / alteradas (`src/glkdiag.cpp`)

### Novas

| Função | Papel |
|---|---|
| `PlaneGeom` / `planeGeom()` | Geometria do plan 1A (pitch, tiling, linhas, bytes) calculada uma vez só. |
| `psrStateName(unsigned)` | Nome do estado do PSR (nomes do i915 v4.19; 7 = « ? »). |
| `doPsr(Text&)` | Seção `PSR` (registros + decodificação). |
| `doGamma(Text&)` | Seção `GAMA` (modo, `PLANE_COLOR_CTL_1_A` decodificado, tabelas legada e de precisão, resumo, restauração de `PREC_PAL_INDEX_A`, teste do BAR0). |
| `doSample(Text&)` | Seção `AMOSTRA` (64 pixels via PTE + página de 4 KB, `PLANE_OFFSET_1_A`, 64 bits, resumo). |
| `writeFilePath(const char*, void*, size_t)` | Escrita de arquivo (fator comum) — devolve o erro de escrita; `writeFile()` passa por ela. |
| `dumpTick(thread_call_param_t, thread_call_param_t)` | Despejo manual completo (em thread), sob o `IOLock`. |
| `sysctlDump(struct sysctl_oid*, void*, int, struct sysctl_req*)` | Handler de `debug.glkfb.dump` (escrita = root, leitura = contador). |
| `dumpSysctlInstall()` | Registro do nó `debug.glkfb` e do OID `debug.glkfb.dump` + `thread_call` do despejo (só com `-glkfbdiag`). |
| globais `dumpCall`, `dumpBusy`, `dumpCount`, `dumpSeq`, `dumpLock` | Estado do despejo sob demanda + serialização com `tick()`. |
| `ensureMmioLocked()` (R2) | Mapeamento do BAR0 **sem** tomar o `IOLock` — para quem já tem o lock (`tick()`, `dumpTick()`). |
| global `dumpFeaturesOk` (R2) | Verdadeiro só se o `IOLock` pôde ser alocado; sem ele, nada do despejo manual nem das etapas automáticas novas é ativado. |

### Alteradas

| Função | Mudança |
|---|---|
| `doFull(Text&)` | Usa `planeGeom()` (cálculo de pitch/tiling/linhas saiu daqui); rótulo do bit 20 = « ordre_RGBX ». |
| `doShot(unsigned)` | Usa `planeGeom()`; idêntico no resultado. |
| `doPhysShot(unsigned)` | Usa `planeGeom()`; idêntico no resultado. |
| `doSample(Text&)` (R2) | Recusa como **ilegível** o pixel que sai do pitch (`px * 4 >= pitch`) ou da altura da geometria (`py = oy + y >= linhas`); a verificação vem antes de qualquer leitura. |
| `tick(...)` | As etapas `DFull` gravam também PSR, GAMA e AMOSTRA (**só** se `dumpFeaturesOk`, R2); a etapa inteira roda sob o `IOLock` compartilhado com o despejo manual; usa `ensureMmioLocked()` (o lock já está tomado). |
| `dumpTick(...)` | Sob o `IOLock`; devolve o erro de escrita e só incrementa `dumpCount` se o arquivo foi gravado; libera a ocupação em todos os caminhos; usa `ensureMmioLocked()`; aborta (com mensagem) se não houver lock (R2). |
| `sysctlDump(...)` | Escrita × leitura distinguidas por `req->newptr`; checagem de root por `proc_suser(req->p) != 0`; ocupação por `OSCompareAndSwap`. |
| `glkDiagStart()` | Aloca o `IOLock` único; **se a alocação falhar**, log explicativo, sem sysctl e sem as seções novas (R2); registra a sysctl `debug.glkfb.dump` (nó + OID) só com `-glkfbdiag`. |
| `ensureMmio()` (R2) | Toma o `dumpLock` ele mesmo e chama `ensureMmioLocked()` (idempotente sob o lock, sem tomada dupla); sem lock, faz o trabalho assim mesmo. |
| `writeFile(const char*, unsigned, void*, size_t)` | Devolve o erro de escrita; fica só com a montagem do nome. |
| `planeGeom()` | Altura X-tiled arredondada para 8 linhas (Y-tiled continua 32). |
| cabeçalho do arquivo | Menção das novas seções, da sysctl, das correções da R1 e das da R2. |
| includes | `+ <sys/sysctl.h>`, `+ <sys/errno.h>`, `+ <sys/proc.h>` (já existentes) e guarda `#ifndef USER_ADDR_NULL`. |

### Documentação

- `docs/troubleshooting.md`: seção da sysctl (com o nó `debug.glkfb`), tabela das seções novas (PSR, GAMA,
  AMOSTRA) com os decodificados da R1, e o parágrafo sobre as páginas físicas da amostra.
- `docs/boot-args.md`: sem mudança na R1 (o nome da sysctl não mudou).
