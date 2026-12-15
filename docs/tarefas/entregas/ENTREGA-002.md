# ENTREGA-002 — PWM da luz de fundo no formato do Gemini Lake

Ficha: `FICHA-002.md` (aprovada em 2026-12-15). Ramo: `ficha-002` (base `ficha-001`, 8017fb8).

## 1. Consultas de documentação

- `FICHA-002.md` (escopo 1–6, critérios de aceite, camadas de segurança) e `.ref/kblfb-trechos.txt`
  (desmontagem do `AppleIntelKBLGraphicsFramebuffer`, Mojave 18A391: `LightUpEDP` em 0x4635a,
  `hwGetCRTC` em 0x2c9ea, `hwSetBacklight` em 0x3d4e6, `WriteRegister32` em 0x26880).
- Código do próprio projeto, para seguir as convenções existentes:
  - `src/glkdiag.cpp` — padrão de rota do FB KBL (`KernelPatcher::RouteRequest` + `routeMultipleLong`
    + `patcher.clearError()`), nomes dos wrappers (`wXxx` / `orgXxx`), uso de `SYSLOG`, leitura do MMIO
    do IGPU.
  - `src/patches.hpp` — patches **E** (`hwSetBacklight`, lê FREQ1 ao vivo e escreve DUTY1) e
    **F** (`hwGetCRTC` lê `DUTY1 & 0xFFFF`), que são a base desta correção.
  - `src/GLKFBPatch.cpp` — leitura de boot-args em `pluginStart()`, ponto de chamada das rotas do FB
    KBL em `onKextLoad()` (ramo `kblKext`, depois de `glkDiagRoute`).
  - `src/glkdiag.hpp` — forma das declarações das funções de rota (uma função por cabeçalho `.hpp`).
- i915 (Linux), **apenas como documentação** (nenhum código GPL copiado): `bxt_enable_backlight`
  (bit 31 de `BXT_BLC_PWM_CTL1` desligado antes de mexer na frequência/ciclo; `BXT_BLC_PWM_FREQ1`;
  `BXT_BLC_PWM_DUTY1`) e `bxt_set_backlight` (`DUTY = nível × período / máximo`).
- Headers do kernel: `PE_parse_boot_argn` (`pexpert/pexpert.h`) e `checkKernelArgument` (Lilu).

## 2. O que foi feito (arquivo:função)

| Arquivo | Função / ponto | O que faz |
|---|---|---|
| `src/backlight.hpp` (novo) | `glkBacklightInit()`, `glkBacklightRoute()` | Declarações públicas, no mesmo formato de `src/glkdiag.hpp`. |
| `src/backlight.cpp` (novo) | `wWrite32()` | Rota de `AppleIntelFramebufferController::WriteRegister32(unsigned long, unsigned int)`; traduz a escrita KBL em 0xC8254 para a sequência Gemini Lake. |
| | `wGetCRTC()` | Rota de `hwGetCRTC(AppleIntelFramebuffer*, AppleIntelDisplayPath*)`; recalcula o nível e o grava em `this+0x2b40` / `this+0x2b44`. |
| | `fbMmio()`, `fbMmioRead()` | Base MMIO do FB (`this+0x19f8`) e leitura dos registros BLC, com teste de ponteiro nulo. |
| | `glkBacklightInit()` | Lê `glkfbpwm` (texto ou número binário ; só 4800…1920000, senão log + 96000) e `-glkfbnopwm`; chamada uma vez, no início do plugin. |
| | `glkBacklightRoute()` | Instala as duas rotas (uma `RouteRequest` para cada), trata a falha de cada uma e só ativa a correção (`backlightActive`) se o patch E foi aplicado **e** as duas rotas deram certo. |
| `src/GLKFBPatch.cpp` | `#include "backlight.hpp"` | Inclui o novo módulo. |
| | `pluginStart()` | Chama `glkBacklightInit()` junto com as demais leituras de boot-args. |
| | `onKextLoad()` (ramo `kblKext`) | Registra no laço dos `glkPatches` se o patch « E » deu certo e passa o resultado a `glkBacklightRoute(patcher, index, address, size, patchEOk)`, chamado depois de `glkDiagRoute(...)`. |
| `build.sh` | linha 15 | `for f in GLKFBPatch glkdiag bmi2hook backlight; do …` — o novo `.cpp` entra na compilação. |
| `docs/boot-args.md` | seção "Backlight" | `glkfbpwm=<contagens>`, `-glkfbnopwm` e a proibição de usar junto com `-igfxblr` / `max-backlight-freq` do WhateverGreen. |
| `docs/framebuffer.md` | tabela de patches | Nova linha **H** (rota em `WriteRegister32` / `hwGetCRTC`) + parágrafo explicando que H não entra na contagem `7/7 patches appliques`. |
| `README.md` | tabela "What works" | Linha "Backlight control" atualizada. |

### Sequência escrita em 0xC8254 (tradução)

1. `max = v >> 16`, `nível = v & 0xFFFF` (formato KBL `(max << 16) | nível`).
2. `DUTY = (uint64_t)nível × F / max` (64 bits; se `max == 0`, `DUTY = F`; limitado a `F`).
3. Se `BXT_BLC_PWM_CTL1` (0xC8250) tem o bit 31 ligado, grava `CTL1` **sem** o bit 31 (i915
   `bxt_enable_backlight`): evita o pisca-pisca com ciclo errado, e **depois** regrava `CTL1` com
   o valor lido (PWM religado). A restituição é indispensable: os chamadores que gravam 0xC8254
   não religam o PWM depois (`hwSetBacklight` a 0x3d52a, `CamelliaTcon2` a 0x70b97 e 0x72960) — sem
   ela, o retroiluminado ficaria apagado. No caminho `LightUpEDP`, o FB grava 0xC8250 = 0xC0000000
   logo em seguida: ali a restituição é inofensiva.
4. Grava `0xC8254 = F` (FREQ1, período) e `0xC8258 = DUTY` (DUTY1).
5. Antes de qualquer leitura/gravação BLC extra (CTL1, FREQ1, DUTY1), exige-se base MMIO não nula,
   tamanho do MMIO (`this+0x1b78`) maior que 4 e `0xC8258 < tamanho - 4` — a mesma condição que o
   próprio FB aplica em `WriteRegister32` (0x2688b). Se a condição falha, a escrita original segue
   intacta e nada é lido.
6. Todas as gravações passam pelo **original** (`orgWrite32`), nunca pela própria rota.
   `0xC8254 = 0` (desligamento pelo `DisableDisplay`) e qualquer outro registro passam sem mudança.

### Recálculo do nível (`hwGetCRTC`)

Chama o original e, só no caminho eDP (`path+0x28 == 3` e `this+0x1c48 != 0`, as condições do código
em 0x2ca14…0x2ca29), recalcula `nível = DUTY1 × max / FREQ1` (`max = this+0x2b48`; se `FREQ1 == 0`
ou `max == 0`, usa `max`; se o resultado passar de `max`, é limitado a `max`) e grava o resultado em
`this+0x2b40` e `this+0x2b44`. O patch **F** continua aplicado e fica inofensivo (o valor é
reescrito logo depois).

## 3. Decisões tomadas

- **F = 96000** (19,2 MHz / 200 Hz, o valor de `intel_backlight` no Linux para este portable).
  `glkfbpwm=<contagens>` aceita só 4800…1920000 (4 kHz…10 Hz); fora disso, log e 96000.
- **O DUTY1 é lido em 32 bits, sem máscara `& 0xFFFF`.** O patch F lê `DUTY1 & 0xFFFF`, o que é
  errado para um período de 96000 (17 bits): acima de ~68 % de brilho a leitura seria truncada e o
  nível devolvido cairia. A rota de `hwGetCRTC` relê o registro completo e reescreve o nível.
- **Condição extra `this+0x2b3c != 0`** (a que o código original testa em 0x2ca03): sem ela, a rota
  escreveria um nível onde o driver original não escreve nada. Com ela, a rota faz exatamente o que
  o caminho eDP do código original faz.
- **Escritas sempre pelo original.** A rota nunca reescreve por si mesma (sem recursão) e não toca
  em nenhum outro registro além de 0xC8250/0xC8254/0xC8258.
- **CTL1 é religado depois da sequência.** A sequência i915 desliga o PWM (bit 31 de CTL1) antes de
  mexer na frequência/ciclo; como os chamadores do FB que gravam 0xC8254 não religam o PWM, a rota
  regrava CTL1 com o valor que tinha lido. Nenhum caminho deixa o PWM desligado.
- **Limite do MMIO igual ao do FB.** Antes de ler/gravar CTL1, FREQ1 ou DUTY1, exige-se base não nula
  e `0xC8258 < tamanho - 4` (tamanho em `this+0x1b78`), que é a condição que o próprio
  `WriteRegister32` aplica (0x2688b). Em caso de falha, a escrita original segue intacta e o
  `hwGetCRTC` não mexe nos níveis.
- **Correção ativa só com o patch E e as duas rotas.** A drape `backlightActive` só vira `true` no fim
  de `glkBacklightRoute`, e só se o patch E (hwSetBacklight) foi aplicado **e** as duas rotas
  (`WriteRegister32` e `hwGetCRTC`) foram posées. Sem o patch E, o FB continua gravando no formato
  KBL e a tradução ficaria incoerente; sem a rota de escrita, o `hwGetCRTC` recalcularia um nível a
  partir de registradores que ninguém reescreveu. Enquanto a drape é falsa, os wrappers só repassam
  ao original (`wGetCRTC` não toca nos níveis). O motivo da inatividade é journalizado.
- **`glkfbpwm` lido como texto ou como número.** O ArgumentBuffer do kernel pode receber o texto
  (`"96000"`) ou, quando o valor é numérico, o número binário (`int`). As duas formas são tratadas
  (ver § 4).
- **Log pelo `SYSLOG`**, com **um contador compartilhado** entre as duas origens de trace, limitado a
  **50 linhas** (critério 5 da ficha), contado de forma atômica (`OSIncrementAtomic`). O rastro
  horodatado de `glkdiag.cpp` é uma função privada daquele arquivo: essas linhas vão, portanto, para
  o log do sistema e não para `glkfb-trace.txt`.
- **Falha de rota**: log + `patcher.clearError()`; a correção inteira fica inativa (ver acima).
- **Sem escrita direta no MMIO.** As escritas passam por `WriteRegister32` do driver, como pede a
  ficha; o patch E (que já escreve `DUTY1` por essa via) mostra que o valor chega ao material.
- **Sem mudança de versão** do kext (fora do escopo da ficha) e sem alteração nos patches A–G.

## 4. Pendências / limitações

- **Compilação não executada aqui**: esta sessão não tem ferramenta de shell (`./build.sh` não pôde
  ser rodado). O código usa apenas APIs já usadas pelo projeto
  (`KernelPatcher::RouteRequest`, `routeMultipleLong`, `clearError`, `SYSLOG`, `checkKernelArgument`)
  mais `PE_parse_boot_argn`. O formato dos `%u` do `SYSLOG` é protegido por casts explícitos
  (`-Wall`).
- **`PE_parse_boot_argn`**: `<pexpert/pexpert.h>` é incluído se existir no SDK; caso contrário, o
  prototype oficial é declarado à mão
  (`extern "C" bool PE_parse_boot_argn(const char *arg_string, void *arg_ptr, int max_arg)`).
  É preciso confirmar no preflight que o símbolo é exportado por um KPI declarado
  (`com.apple.kpi.unsupported` já consta do `Info.plist`) — `tools/check-syms.py` faz essa checagem.
- **Leitura de `glkfbpwm`**: o buffer é um `char[24]` zerado, lido com `PE_parse_boot_argn`
  (`sizeof(buf)`); a conversão é feita à mão, porque o kernel pode escrever **texto** (`"96000"`) ou
  **o número binário** (`int`, quando o valor é numérico): no texto, só dígitos decimais, no máximo 9
  (sem overflow, acumulação em `uint64_t`); no binário, os 4 primeiros bytes lidos como `int32_t`
  (negativo = inválido). Só 4800…1920000 é aceito; qualquer outra coisa é journalizada e o período
  volta a 96000.
- **Testes no notebook** (todos os critérios que exigem o material): a cargo do engenheiro, como
  previsto pela ficha.
- **Registradores aceitos por `WriteRegister32`**: o desmontagem (`.ref/kblfb-trechos.txt`, 0x26880)
  mostra um grande chaveamento pelo número do registrador, e 0xC8250/0xC8254/0xC8258 não aparecem
  explicitamente nessa lista. Por outro lado, os despejos da ficha 001 mostram que o valor chega ao
  material (`FREQ1 = 0x056C02E0` = `(0x056C << 16) | 0x02E0`, escrito pelo driver; `DUTY1 =
  0x02E00186`, escrito pelo patch E por essa mesma via). **A confirmar** no despejo com `-glkfbdiag`
  depois da correção (FREQ1 deve valer 96000 = 0x17700). Se as escritas fossem de fato ignoradas,
  seria preciso escrever direto no MMIO (os mesmos três registradores, os mesmos valores) — fora do
  escopo da ficha, não foi feito.
- **`glkfbpwm` não numérico** (`glkfbpwm=abc`): o buffer é lido de qualquer modo, o valor é
  recusado pela validação (nada de dígitos, ou leitura binária fora da faixa) e o caso é
  journalizado (`backlight : glkfbpwm illisible` ou `… hors limites`), com 96000 em vigor. Os valores
  fora de faixa (ex. `1`, `99999999`) são journalizados do mesmo jeito.
- **Sem tratamento do ciclo de tela/reacendimento** (fora do escopo) e sem tela externa.
- **Sem suspensão** e sem nova versão do kext (fora do escopo).

## 5. Ataques notados e não cobertos

- **Corrida entre threads**: a rota roda no contexto do framebuffer; a base MMIO (`this+0x19f8`) é
  lida sem trava (o ponteiro é testado). A sequência CTL1 → FREQ1 → DUTY1 não é atômica (o i915
  faz o mesmo): uma leitura concorrente pode ver um estado intermediário.
- **Serialização: limitação aceita.** A sequência H (a rota de `WriteRegister32`) e o patch E
  (`hwSetBacklight`) dependem **da serialização própria do framebuffer**: as funções do controlador
  (`WriteRegister32`, `hwGetCRTC`, `hwSetBacklight`) são chamadas pelo próprio FB, no seu gate /
  workloop, e é essa serialização que garante que ninguém escreve em `BXT_BLC_PWM_FREQ1` /
  `BXT_BLC_PWM_DUTY1` no meio da sequência. **O plugin não acrescenta trava própria** (nem para a
  sequência CTL1 → FREQ1 → DUTY1 → CTL1, nem para o recálculo do nível): se um outro caminho do
  kernel escrevesse nesses registradores fora do gate do FB, as duas escritas se atropelariam.
- **Escrita concorrente por terceiros**: se o WhateverGreen (`-igfxblr`, `max-backlight-freq`) ou
  outro driver escrever ao mesmo tempo em `BXT_BLC_PWM_FREQ1`/`DUTY1`, os dois se atropelam.
  Documentado em `docs/boot-args.md`, não tratado.
- **Registradores KBL × Gemini Lake**: a correção vale para todas as escritas em 0xC8254 do FB,
  mesmo que outro caminho usasse esse registrador para outra coisa. Neste portable, 0xC8254 é mesmo
  `BXT_BLC_PWM_FREQ1` (desmontagem e despejos).
- **Estouramentos de inteiro**: todos os produtos (`nível × F`, `DUTY × max`) são calculados em 64
  bits; os valores escritos são limitados (`DUTY ≤ F ≤ 1920000`, `nível ≤ max`); o nível gravado em
  `0x2b40`/`0x2b44` cabe em 16 bits (o driver o relê com `movzwl`).
- **Divisão por zero**: protegida (`max == 0` → `DUTY = F`; `FREQ1 == 0` ou `max == 0` no
  `hwGetCRTC` → nível = `max`).
- **Ponteiro MMIO nulo ou MMIO curto**: se `this+0x19f8` for nulo, ou se o tamanho do MMIO
  (`this+0x1b78`) não permitir `0xC8258 < tamanho - 4`, nenhum registrador BLC é lido nem escrito
  (apenas o valor pedido é repassado ao original, e o `hwGetCRTC` não mexe nos níveis).
- **PWM nunca deixado desligado**: se a sequência cortou o PWM (bit 31 de CTL1), CTL1 é regravado
  com o valor lido — nenhum caminho (inclusive `CamelliaTcon2` e o `hwSetBacklight` original) deixa
  o retroiluminado apagado.
- **Valor `0xC8254 = 0`**: repassado como está (é a extinção deliberada do FB).
- **Entradas**: apenas o boot-arg `glkfbpwm` entra no código; é controlado (root) e limitado.

## 6. Critérios de aceite da ficha → como o código atende

| Critério | Resposta do código | Onde |
|---|---|---|
| Compila sem aviso novo (`./build.sh <Lilu 1.7.2 DEBUG> <MacKernelSDK>`) | O novo `.cpp` entrou na lista de compilação; só APIs já usadas pelo projeto mais `PE_parse_boot_argn` (prototype de reserva se o SDK não tiver `pexpert/pexpert.h`); `%u` protegidos por casts. **A compilação fica a cargo do engenheiro** (sem shell nesta sessão). | `build.sh:15`, `src/backlight.cpp` |
| PNLF ligado: a tela de login aparece sozinha, sem tela preta | A escrita KBL em 0xC8254 deixa de fixar um período aberrante: `FREQ1 = 96000` (200 Hz) e `DUTY1 = nível × 96000 / max`. Teste de material a cargo do engenheiro. | `src/backlight.cpp:wWrite32` |
| Sem pisca-pisca; FREQ1 = 96000 (0x17700) e DUTY1 proporcional ao brilho | Valores escritos: `0xC8254 = 96000` e `0xC8258 = nível × 96000 / max` (limitado); a linha de trace mostra o valor recebido e os valores gravados. O PWM, cortado durante a sequência (bit 31 de CTL1), é religado em seguida (CTL1 regravado com o valor lido). | `wWrite32`, trace `backlight : ecriture KBL 0x… -> FREQ1 …, DUTY1 …` |
| A tecla de brilho muda o brilho em vários degraus, do mínimo ao máximo, sem apagar de vez no mínimo | Cada mudança de nível passa por `WriteRegister32` e é traduzida. No mínimo, o FB escreve `0` em 0xC8254: esse valor é **repassado sem mudança** (sem `FREQ1 = 0` que mataria o PWM). | `wWrite32` (teste `val == 0`) |
| O brilho escolhido continua depois de um reinício (`hwGetCRTC` devolve o nível certo) | `hwGetCRTC` recalcula `nível = DUTY1 × max / FREQ1` e o grava em `this+0x2b40` e `this+0x2b44`, de onde o FB relê o nível para montar `(max << 16) | nível`. | `src/backlight.cpp:wGetCRTC` |
| Ciclo de tela (`pmset displaysleepnow` e acordar): imagem e o mesmo brilho | Ao acordar, o FB reescreve o nível (`LightUpEDP`) → retraduzido, período sempre 96000. Não verificado aqui (material). | `wWrite32` |
| Sem PNLF: tudo igual a hoje | Sem PNLF o FB escreve `0x056C056C` (nível = max = 100 %): a tradução dá `FREQ1 = 96000` e `DUTY1 = 96000`, ou seja 100 % de ciclo — mesmo rendu de hoje, sem pisca-pisca e com o período certo. | `wWrite32` |
| Com `-glkfbnopwm`: os valores do PWM voltam a ser os de hoje | `glkBacklightInit()` põe `backlightOn = false`; `glkBacklightRoute()` não instala **nenhuma** rota (log « correction desactivee ») → o FB KBL escreve como antes. | `src/backlight.cpp:glkBacklightInit/glkBacklightRoute` |
| `glkfbpwm=1` e `glkfbpwm=99999999`: log de valor inválido e uso de 96000 | `PE_parse_boot_argn("glkfbpwm", buf, sizeof(buf))` num `char[24]` zerado, conversão à mão (texto: só dígitos, 9 no máximo; número binário: 4 primeiros bytes em `int32_t`, negativo = inválido) e depois o teste `v >= 4800 && v <= 1920000`; senão `SYSLOG(« backlight : glkfbpwm=%u hors limites (%u..%u) -> %u »)` e volta a 96000. | `src/backlight.cpp:glkBacklightInit` |
| Nenhuma divisão por zero possível (FREQ1 = 0 depois do `DisableDisplay`, máximo = 0) | `DUTY = max ? … : F` (sem divisão quando `max == 0`); no `hwGetCRTC`, a divisão só ocorre se `FREQ1 != 0 && max != 0`, senão o nível vale `max`. | `wWrite32`, `wGetCRTC` |
| Falha de rota (símbolo não achado): log e o plugin segue sem a correção, sem panic | Cada rota é instalada separadamente, com `SYSLOG` + `patcher.clearError()` em caso de falha; a correção só fica ativa (`backlightActive`) se o patch **E** foi aplicado **e** as duas rotas deram certo — caso contrário, os wrappers só repassam ao original (e o `hwGetCRTC` não mexe nos níveis). Sem exceção e sem pânico. | `src/backlight.cpp:glkBacklightRoute`, `src/GLKFBPatch.cpp:onKextLoad` |
| (Escopo 5) Trace limitada às 50 primeiras linhas | `backlightDiag = -glkfbdiag && !-glkfbnodiag`; contador compartilhado `backlightTraces` (incrementado atomicamente com `OSIncrementAtomic`), limitado a 50 (`kTraceMax`). | `src/backlight.cpp` |

## 7. Verificação no notebook (a cargo do engenheiro)

1. `./build.sh <Lilu 1.7.2 DEBUG.kext> <MacKernelSDK>` e depois `tools/preflight.py` /
   `tools/check-syms.py`.
2. Com PNLF e `-glkfbdiag`: conferir no log
   `backlight : ecriture KBL 0x… -> FREQ1 96000, DUTY1 …` e, no despejo, `FREQ1 = 0x17700` com
   `DUTY1` proporcional ao nível.
3. Sem PNLF: imagem normal, sem pisca-pisca.
4. `-glkfbnopwm`: retorno ao comportamento atual (contra-teste).
5. `glkfbpwm=1` e depois `glkfbpwm=99999999`: log de valor inválido, 96000 mantido.
6. No log do boot, conferir a linha de estado da correção:
   `backlight : correction PWM active (patch E OK, deux routes posees), FREQ1 96000`.
   Se aparecer `… inactive` (patch E não aplicado, rota ausente ou `-glkfbnopwm`), a correção não
   está ativa — o log dá o motivo.

## 8. Rodada R1 (Codex)

Revisão R1 do diff da entrega (`a471c7a`), feita pelo Codex e conferida pelo engenheiro. As sete
observações foram corrigidas; nada ficou pendente.

| Item | O que mudou |
|---|---|
| 1 — CTL1 religado | `wWrite32` (`src/backlight.cpp`) guarda a leitura de `BXT_BLC_PWM_CTL1` (0xC8250): se o bit 31 estava ligado, corta o PWM, grava FREQ1 e DUTY1 e **depois regrava CTL1 com o valor de origem** (PWM religado). Sem isso, os chamadores que gravam 0xC8254 sem religar o PWM deixariam o retroiluminado apagado: `hwSetBacklight` original (0x3d52a, quando o patch E falha), `CamelliaTcon2` (0x70b97: `(max << 16) \| nível`; 0x72960: `max << 16`). No caminho `LightUpEDP`, o FB grava 0xC8250 = 0xC0000000 logo depois — a restituição é inofensiva. |
| 2 — ativação condicional | Nova drape `backlightActive` (`src/backlight.cpp`): só vira `true` **no fim** de `glkBacklightRoute`, e só se o patch E foi aplicado **e** as duas rotas (`WriteRegister32` e `hwGetCRTC`) foram posées. `src/GLKFBPatch.cpp` registra no laço dos `glkPatches` o sucesso do patch cujo nome começa por « E » e passa esse dado a `glkBacklightRoute` (novo parâmetro `bool patchEOk`). Enquanto a drape é falsa, os wrappers só repassam ao original — e o `wGetCRTC` não mexe nos níveis. O motivo da inatividade é journalizado (`patch E … non applique`, `route … ECHEC`, `routes manquantes`, `-glkfbnopwm`). |
| 3 — limite do MMIO | Nova função `fbBlcAccessible()`: antes de **qualquer** leitura/gravação BLC extra (CTL1, FREQ1, DUTY1) exige base MMIO não nula, tamanho (`this+0x1b78`) maior que 4 e `0xC8258 < tamanho - 4` — exatamente a condição que o FB aplica em `WriteRegister32` (0x2688b: `movl 0x1b78(%rdi),%eax ; addl $-4,%eax ; cmp reg,%rax ; jbe`). Se falhar: `wWrite32` repassa `(reg, val)` originais ao original e retorna; `wGetCRTC` não mexe nos níveis. |
| 4 — boot-arg `glkfbpwm` | Prototypage oficial `extern "C" bool PE_parse_boot_argn(const char *arg_string, void *arg_ptr, int max_arg)` (só quando `<pexpert/pexpert.h>` não existe no SDK). Leitura num `char[24]` zerado (`PE_parse_boot_argn` com `sizeof(buf)`) e conversão à mão: texto → só dígitos decimais, no máximo 9, sem overflow (acumulação em `uint64_t`); número → os 4 primeiros bytes lidos como `int32_t` (negativo = inválido). O kernel escreve o **número binário** quando o valor é numérico: os dois casos são tratados. Só 4800…1920000 é aceito; qualquer outra coisa → `SYSLOG` + 96000. |
| 5 — contador de logs | O contador de linhas de trace passou a ser `volatile SInt32`, incrementado por `OSIncrementAtomic`: duas chamadas concorrentes não podem ultrapassar as 50 linhas. A limitação aceita (a sequência H e o patch E dependem da serialização própria do framebuffer — as funções do controlador rodam no gate/workloop do FB —, sem trava do plugin) está documentada em § 5. |
| 6 — README | A linha « Backlight control » da tabela « What works » não afirma mais que o recurso funciona: passa a dizer que está **pendente de validação no notebook (ficha 002)**. |
| 7 — caminho rápido | Em `wWrite32`, a comparação `reg != kBlkFreq1` vem **primeiro**, antes de qualquer outra verificação: o caso comum (registro qualquer) chama o original imediatamente. |

Arquivos tocados: `src/backlight.cpp`, `src/backlight.hpp`, `src/GLKFBPatch.cpp`, `README.md`,
`ENTREGA-002.md`.

## Rodada R2

Última rodada da ficha 002: corrigidos **somente** os itens 4 e 5 da análise do Codex sobre a R1
(`b8949d1`). Arquivos tocados: `src/backlight.cpp` (código) e `ENTREGA-002.md` (este texto); nada
mais foi alterado.

| Item | O que mudou |
|---|---|
| 4 — leitura do `glkfbpwm` (redesenho) | A leitura passava por `PE_parse_boot_argn`, cujo buffer é **ambíguo**: o XNU grava o número como `int32` binário e o texto no mesmo buffer (4295063296 virava 96000, `"aa"` virava 24929 e 96048 era rejeitado). O valor é agora lido no **texto bruto** dos boot-args: `extern "C" char *PE_boot_args(void);` (declarado à mão só quando `<pexpert/pexpert.h>` não está incluído). O argumento `glkfbpwm=` é procurado como **palavra inteira** (início da linha ou precedido de um espaço) e o valor vai do `=` até o próximo espaço (ou o fim da linha). É aceito **apenas**: 1 a 9 dígitos decimais e nada mais, com o valor em **4800…1920000** (cumul em `uint64_t`, sem overflow possível). Qualquer outra coisa — valor vazio, não-dígito, mais de 9 dígitos, fora da faixa — dá `SYSLOG` e mantém 96000. Se `PE_boot_args()` devolver `nullptr`: 96000, **sem log de erro**. O código antigo de `PE_parse_boot_argn` para `glkfbpwm` (e a declaração `extern` dele, agora sem uso) foi removido. |
| 5 — contador de log | `OSIncrementAtomic` devolve o valor **anterior** do atômico: a comparação `> kTraceMax` deixava passar 51 linhas. Passou para `>= kTraceMax` — as 50 primeiras linhas passam (valores anteriores 0..49), a seguinte é recusada: **no máximo 50 linhas**. |

### Detalhes da nova leitura (item 4)

- Novas funções em `src/backlight.cpp` (namespace anônimo):
  - `isFreqArgWord()` — o ponteiro aponta para o início da palavra `glkfbpwm`? A comparação para
    no primeiro caractere nulo, logo **nenhuma leitura passa do terminador** da string.
  - `findFreqArg()` — percorre as palavras da linha de comando (separadas por espaços) e devolve o
    início do valor; devolve `true` só se a palavra `glkfbpwm` foi achada como palavra inteira.
  - `parseFreqValue()` — enum `FreqArg` (`Ok` / `Empty` / `Bad` / `TooLong`): conta de 1 a 9
    dígitos decimais em `uint64_t`; qualquer caractere não numérico devolve `Bad`, o 10º dígito
    devolve `TooLong`, e a ausência de dígitos devolve `Empty`.
- Mensagens de log (todas com 96000 em vigor): `glkfbpwm=%u hors limites (%u..%u) -> %u`,
  `glkfbpwm sans valeur -> %u`, `glkfbpwm trop long (9 chiffres maximum) -> %u`,
  `glkfbpwm non numerique -> %u`.
- **Decisão**: argumento **ausente** na linha de comando → nada é journalizado (o período padrão
  96000 se aplica); é o caso normal de quem não usa o boot-arg. O journalamento cobre os valores
  presentes e inválidos (inclusive `glkfbpwm=` sem valor e `glkfbpwm` sem `=`), como pede a
  instrução da rodada.
- `PE_boot_args()` devolvendo `nullptr` (estado anômalo do núcleo): 96000 sem log de erro, como
  pedido.
- `PE_parse_boot_argn` não é mais usado por este arquivo; os outros boot-args
  (`-glkfbnopwm`, `-glkfbdiag`, `-glkfbnodiag`) continuam lidos por `checkKernelArgument` (Lilu),
  que trabalha sobre o texto desambiguado.
