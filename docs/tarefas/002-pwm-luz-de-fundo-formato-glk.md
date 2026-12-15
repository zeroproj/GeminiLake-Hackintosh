# 002 — PWM da luz de fundo no formato do Gemini Lake (brilho sem tela preta e sem pisca-pisca)

- Tipo: Risco (código de kernel que **grava** registradores da luz de fundo; erro pode apagar a tela ou dar panic)
- Desenvolvedor: MiniMax M3 (OpenCode)
- Analista: Codex (revisão do diff, só leitura)
- Depende de: 001 (diagnóstico; ramo `ficha-001` do GLKFBPatch, base 8017fb8)
- Status: concluída (brilho validado no notebook em 2026-12-15; tela preta no boot NÃO resolvida por esta ficha — não era o PWM)
- Aprovada: 2026-12-15 "Aprovo"
- Base do desenvolvedor: ramo `ficha-002` a partir de `ficha-001` (8017fb8)
- Histórico: docs/tarefas/historico/002.md

## Estado
- Onde parou: aprovada; ramo `ficha-002` criado e despachado ao MiniMax M3.
- Próximo passo: entrega → compilação → revisão do Codex.
- Rodada: —

## Objetivo
Com o SSDT-PNLF (controle de brilho do macOS) a tela fica preta no boot e depois pisca; sem ele a imagem é normal,
mas o brilho é fixo. Os despejos da ficha 001 mostraram que vídeo, gama e PSR estão certos e que **só o PWM da luz
de fundo** está errado (`docs/SESSOES.md`, 15/12, teste 001 e boot de referência):

- O framebuffer do Kaby Lake (`AppleIntelKBLGraphicsFramebuffer`, Mojave 18A391) grava em **0xC8254** o valor do
  registrador BLC_PWM_PCH_CTL2 do Kaby Lake: `(máximo << 16) | nível`. No Gemini Lake, 0xC8254 é
  **BXT_BLC_PWM_FREQ1** (período em contagens do relógio de 19,2 MHz). O ponto que grava é
  `AppleIntelFramebufferController::LightUpEDP(...)`, offset 0x4651f (`movl 0x2b48(%rbx),%edx; shll $16,%edx;
  orl <nível>,%edx; movl $0xc8254,%esi; call WriteRegister32`), seguido de `WriteRegister32(0xC8250, 0xC0000000)`.
  `DisableDisplay` grava 0 em 0xC8254 e 0xC8250 (desliga; está certo).
- O patch E do GLKFBPatch (`hwSetBacklight`) já grava **0xC8258 (DUTY1) = nível × FREQ1 / máximo**, lendo o FREQ1
  ao vivo. O patch F (`hwGetCRTC`) lê o nível atual como `DUTY1 & 0xFFFF` e guarda em `this+0x2b40`/`this+0x2b44`.
- Sem PNLF: FREQ1 = DUTY1 = 0x056C056C (100% constante, por coincidência). Com PNLF: FREQ1 0x056C02E0, DUTY1
  0x02E00186 → período de ~4,7 s (pisca-pisca; tela preta até um ciclo de tela).
- No Linux, `intel_backlight` deste notebook tinha **max = 96000** (= 19,2 MHz / 200 Hz): é o FREQ1 certo.

A ficha faz o GLKFBPatch traduzir essa gravação para o formato do Gemini Lake e ajusta a leitura do nível, para o
brilho funcionar pela tecla, sem tela preta e sem pisca-pisca.

## Escopo
- Inclui (arquivo novo `src/backlight.cpp` + `src/backlight.hpp`, registro no `GLKFBPatch.cpp` junto das outras
  rotas do FB KBL, e documentação):
  1. **Rota em `AppleIntelFramebufferController::WriteRegister32(unsigned long, unsigned int)`**
     (`__ZN31AppleIntelFramebufferController15WriteRegister32Emj`, confirmar o nome em `.ref`/no binário pelo
     `check-syms.py`). O desvio tem de ser barato: comparar o registrador primeiro e chamar o original direto em
     todos os outros casos.
     - Registrador 0xC8254 com valor **≠ 0** (formato KBL): `máximo = v >> 16`, `nível = v & 0xFFFF`.
       Sequência do i915 `bxt_enable_backlight`: se BXT_BLC_PWM_CTL1 (0xC8250) tiver o bit 31 ligado, gravar
       CTL1 sem o bit 31; gravar FREQ1 = **F**; gravar DUTY1 (0xC8258) = `nível × F / máximo` (64 bits; se
       `máximo == 0`, DUTY1 = F; limitar a F). Não religar o CTL1: o FB grava 0xC8250 = 0xC0000000 logo depois.
     - Registrador 0xC8254 com valor **0** e todos os outros registradores: passar sem mudança.
     - As gravações feitas pela rota usam o **original** (nunca a própria rota).
  2. **Rota em `AppleIntelFramebufferController::hwGetCRTC(AppleIntelFramebuffer*, AppleIntelDisplayPath*)`**:
     chamar o original e, só se ele tomou o caminho do eDP (`path+0x28 == 3` e `this+0x1c48 != 0`, as mesmas
     condições do código em 0x2ca14…0x2ca29), recalcular o nível como `DUTY1 × máximo / FREQ1`
     (`máximo = this+0x2b48`; se FREQ1 for 0 ou o resultado passar de `máximo`, usar `máximo`) e gravar em
     `this+0x2b40` e `this+0x2b44`. O patch F continua aplicado (fica inofensivo).
  3. **F**: padrão **96000** (200 Hz). Boot-arg `glkfbpwm=<contagens>` muda o valor; aceitar só 4800…1920000
     (4 kHz…10 Hz); fora disso, log e usar 96000.
  4. Boot-arg `-glkfbnopwm` desliga as duas rotas (volta ao comportamento atual).
  5. Com `-glkfbdiag`: uma linha no rastro por gravação traduzida (valor KBL recebido → FREQ1/DUTY1 gravados) e por
     recálculo em `hwGetCRTC`, limitada às 50 primeiras para não encher o log.
  6. Documentação: `docs/boot-args.md` (`glkfbpwm`, `-glkfbnopwm`), `docs/framebuffer.md` (linha nova na tabela
     de patches: H, rota em WriteRegister32/hwGetCRTC), README (linha "Backlight control").
- Não inclui: mudanças nos patches A–G; gravação em qualquer outro registrador; mudar o `max-backlight-freq`/
  `-igfxblr` do WhateverGreen (não usar junto; dizer isso na doc); suspensão; versão nova do kext.

## Critérios de aceite
- [ ] Compila sem aviso novo com `./build.sh <Lilu 1.7.2 DEBUG.kext> <MacKernelSDK>` (o Claude roda no Mac M3).
- [ ] Notebook com PNLF ligado (o Claude testa, com autorização): a tela de login aparece sozinha, sem tela preta.
- [ ] Sem pisca-pisca com PNLF; FREQ1 = 96000 (0x17700) e DUTY1 proporcional ao brilho no despejo (`-glkfbdiag`).
- [ ] A tecla de brilho muda o brilho em vários degraus, do mínimo ao máximo, sem apagar de vez no mínimo.
- [ ] O brilho escolhido continua depois de um reinício (o `hwGetCRTC` devolve o nível certo).
- [ ] Ciclo de tela (`pmset displaysleepnow` e acordar) volta com imagem e com o mesmo brilho.
- [ ] Sem PNLF: tudo igual a hoje (imagem, sem pisca-pisca).
- [ ] Com `-glkfbnopwm`: os valores do PWM voltam a ser os de hoje (contra-teste).
- [ ] `glkfbpwm=1` e `glkfbpwm=99999999`: log de valor inválido e uso de 96000 (contra-teste).
- [ ] Nenhuma divisão por zero possível (FREQ1 = 0 depois do `DisableDisplay`, `máximo = 0`).
- [ ] Falha de rota (símbolo não achado): log e o plugin segue sem a correção, sem panic.

## Camadas de segurança
- Aplicadas: escrita restrita a 0xC8250/0xC8254/0xC8258 e só no caminho descrito; valores limitados; aritmética em
  64 bits; opção de desligar (`-glkfbnopwm`); rotas que falham não derrubam o plugin.
- Não aplicáveis: login, rede, dados do usuário, dependências novas.

## Dependências externas nos testes
- Nenhuma. Compilação: Lilu 1.7.2 DEBUG e MacKernelSDK (mesmos da ficha 001).

## Muda junto com
- Onde o conceito já mora: patches E e F (`src/patches.hpp`, gerados por `tools/gen-patches.py`), rotas do FB KBL
  em `GLKFBPatch.cpp`/`glkdiag.cpp` (padrão `KernelPatcher::RouteRequest` + `routeMultipleLong`), leitura de
  boot-args no `GLKFBPatch.cpp`.
- O que a ficha junta num lugar só: tudo do PWM da luz de fundo em `src/backlight.cpp`.

## Mudança de identidade
- Não se aplica.

## Arquivos de teste protegidos
- Nenhum (o repositório não tem testes automatizados do plugin).

## Créditos e licença
- GLKFBPatch é BSD-3-Clause, © 3CatSpam: manter o cabeçalho e a licença. Código e comentários do plugin em francês,
  como o resto do projeto. Referência da sequência: i915 (`bxt_enable_backlight`, `bxt_set_backlight`), só como
  documentação (não copiar código GPL).

## Entrega (preenchida pelo desenvolvedor)
- Consultas de documentação:
- O que foi feito:
- Decisões tomadas:
- Pendências / limitações:
- Ataques notados e não cobertos:

## Rodadas
- R1: —

## Resultado da implementação (2026-12-15)
- Ramo `ficha-002` do GLKFBPatch: a471c7a (implementação; 2 despachos pararam sem escrever, o 3º com passos
  explícitos funcionou), b8949d1 (R1: 7 achados do Codex, 3 ALTOS — CTL1 deixado desligado por outros chamadores,
  correção pela metade se uma rota falhasse, limite do MMIO), 9838353 (R2: glkfbpwm lido do texto bruto dos
  boot-args, contador de log).
- Conferência final do Codex: itens fechados; sem risco ALTO no diff completo. Achado MÉDIO restante aceito pelo
  engenheiro como limitação (não bloqueia o teste): `findFreqArg` aceita `glkfbpwm4800` sem `=` e para no primeiro
  argumento com o mesmo prefixo. Só afeta um boot-arg digitado errado; a faixa 4800…1920000 continua garantida.
  O teste usa o padrão (96000), sem `glkfbpwm`.

## Teste no notebook (2026-12-15)
- Correção ativa e com os valores previstos (FREQ1 96000, DUTY1 proporcional). Tecla de brilho validada pelo
  usuário, sem pisca-pisca. Critérios pendentes: brilho depois de reinício (o macOS aplicou 819/1024 salvo),
  `-glkfbnopwm` e `glkfbpwm` inválido (contra-testes) não feitos.
- A tela preta no boot continua com o PWM certo: a causa está em outro lugar (ver `docs/SESSOES.md`).
