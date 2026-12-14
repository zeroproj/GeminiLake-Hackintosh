# Instruções para sessões de IA neste projeto

Projeto: macOS Mojave no notebook NHJ-W11H-CE2 (Celeron N4020, UHD 600 Gemini Lake) via OpenCore + GLKFBPatch.

## Ao iniciar
1. Ler `PROJECT_STATE.md` (estado técnico atual e próximas ações) e `docs/SESSOES.md` (decisões do usuário).
2. Se estiver rodando a partir do pendrive GLKMOJAVE em outro computador: o hardware-alvo NÃO é esta máquina;
   não rodar inventário/ACPI aqui.
   Se estiver no **Mojave do próprio notebook** (sessão 5 em diante): este É o hardware-alvo. Primeiro passo:
   `sudo bash scripts/mojave-pos-instalacao.sh` (ver "Próximas ações" no PROJECT_STATE.md).
3. Comunicação e documentação em **português brasileiro**.

## Ao encerrar (ou a cada marco)
- Atualizar `PROJECT_STATE.md` e acrescentar a sessão em `docs/SESSOES.md`.
- Commit git local (identidade do repo: "GeminiLake-Hackintosh <dev@localhost>").
- Se houver pendrive montado: `bash scripts/sync-pendrive.sh push`.

## Regras do usuário
- Pedir autorização antes de: formatar/particionar, gravar discos, reiniciar/desligar, mexer no bootloader do Linux,
  firmware/BIOS, operações privilegiadas significativas, publicar qualquer coisa.
- eMMC interno (`mmcblk0`): por decisão do usuário (sessão 2) será apagado para instalar o macOS em single boot.
  Apagar só pelo `install.sh` na Recovery, depois de `scripts/coleta-linux.sh` rodado.
- Não inventar resultados; classificar componentes (validado / parcial / experimental / não testado / incompatível / bloqueado).
- Não registrar senhas, seriais (SMBIOS fica só em `backups/smbios.local.plist`) ou chaves em commits.
- Preservar créditos/licenças: GLKFBPatch e mojave-unowhy-y13 são BSD-3-Clause, © 3CatSpam.

## Mapa rápido
- `scripts/build-efi.py <debug|release> upstream/OpenCore-1.0.8/DEBUG` — gera EFI + ocvalidate
- `scripts/extract-installer.sh <dmg>` — extrai e verifica 18A391
- `scripts/add-installer-to-key.sh <pasta>` — etapa 2 do pendrive
- `docs/primeiro-boot.md` — roteiro de boot/instalação
- `upstream/` — fontes de terceiros (fora do git; commits em `upstream/VERSIONS.txt`)
