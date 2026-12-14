# Primeiro boot (EFI debug) — roteiro

Pré-requisitos: pendrive criado por `scripts/make-key-linux.sh`, SSD externo USB conectado, carregador conectado.
O eMMC interno (Linux) **não é alterado** em nenhum passo.

1. Desligar. Ligar e abrir o menu de boot do firmware AMI (testar F7 / F11 / Esc; ou BIOS > Save & Exit > Boot Override).
2. Escolher o pendrive (UEFI). Deve aparecer o picker do OpenCore.
   - Se não aparecer: anotar a tela; o log fica em `EFI/OC/` ou na raiz da ESP do pendrive (`opencore-*.txt`).
3. Escolher **macOS Base System** (Recovery). Boot em modo verbose (`-v`).
   - Kernel panic / reboot: fotografar a última tela.
4. Na Recovery: Utilitários > Terminal:
   ```
   date 0701150019        # o próprio script também faz isso; certificados de 2018 vencidos
   sh /Volumes/GLKMOJAVE/install/install.sh
   ```
   Escolher o SSD externo pelo identificador (`diskN`), digitar ERASE. 1–2 horas.
5. Ao terminar, reiniciar, abrir o menu de boot do firmware e escolher o **SSD externo**.
6. Voltar ao Linux para análise: os logs ficam em
   - `GLKMOJAVE/install/install.log` (pendrive)
   - `opencore-*.txt` na ESP do pendrive / do SSD
   - no macOS: `/Library/Y13/install.log`, `/Library/Y13/firstboot.log`

Atenção: `date` na Recovery pode gravar 2019 no relógio do hardware. Ao voltar ao Linux, a hora se corrige via NTP
(se não: `sudo timedatectl set-ntp true`).
