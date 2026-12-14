# Primeiro boot e instalação no eMMC interno (EFI debug) — roteiro

Decisão do usuário (sessão 2): **single boot no eMMC interno — o Linux Mint é apagado.**
Pré-requisitos: `sudo bash scripts/coleta-linux.sh` rodado (não há volta ao Linux depois), arquivos pessoais
copiados, pendrive completo (etapa 2) e atualizado (`bash scripts/atualiza-efi-pendrive.sh`), carregador conectado.

1. Desligar. Ligar e abrir o menu de boot do firmware AMI (testar F7 / F11 / Esc; ou BIOS > Save & Exit > Boot Override).
2. Escolher o pendrive (UEFI). Deve aparecer o picker do OpenCore.
   - Se não aparecer: anotar a tela; o log fica na raiz do pendrive (`opencore-*.txt`). Nada foi apagado ainda:
     o Linux continua inicializando normalmente.
3. Escolher **macOS Base System** (Recovery). Boot em modo verbose (`-v`).
   - Kernel panic / reboot: fotografar a última tela. Nada foi apagado ainda.
4. **Antes de instalar**, na Recovery: Utilitários > Utilitário de Disco. O eMMC interno (~115 GB) precisa aparecer.
   Se não aparecer, o EmeraldSDHC não funcionou: **não continuar**; voltar ao Linux e relatar.
5. Utilitários > Terminal:
   ```
   date 0701150019        # o próprio script também faz isso; certificados de 2018 vencidos
   sh /Volumes/GLKMOJAVE/install/install.sh
   ```
   O script detecta o eMMC sozinho, mostra as partições e pede **ERASE**. A partir daqui o Linux é apagado.
   Duração: 1–2 horas.
6. Ao terminar, reiniciar **sem tirar o pendrive** na primeira vez (se o eMMC não iniciar, o pendrive ainda inicia
   o OpenCore e a Recovery). O macOS vira o disco de inicialização (`bless --setBoot`).
7. Logs: `GLKMOJAVE/install/install.log` (pendrive), `opencore-*.txt` nas ESPs,
   no macOS `/Library/Y13/install.log` e `/Library/Y13/firstboot.log`.
   A partir daqui o trabalho continua **no próprio macOS** (dados do Linux em `hardware/coleta-linux/`).
