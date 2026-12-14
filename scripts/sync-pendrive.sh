#!/bin/bash
# Sincroniza o projeto entre o computador e o pendrive GLKMOJAVE.
#     bash scripts/sync-pendrive.sh push   # computador -> pendrive
#     bash scripts/sync-pendrive.sh pull   # pendrive  -> computador
#     bash scripts/sync-pendrive.sh status # mostra o último commit de cada lado
# O pendrive precisa estar montado (gerenciador de arquivos) ou passe o ponto de montagem em GLK_MNT.
# Usa git (histórico preservado). Arquivos grandes do instalador ficam fora (estão em GLKMOJAVE/install/).
set -euo pipefail
LOCAL="$(cd "$(dirname "$0")/.." && pwd)"
MNT="${GLK_MNT:-$(findmnt -rno TARGET -S LABEL=GLKMOJAVE 2>/dev/null | head -1)}"
[ -n "$MNT" ] && [ -d "$MNT" ] || { echo "Pendrive GLKMOJAVE não montado (abra-o no gerenciador de arquivos ou defina GLK_MNT)."; exit 1; }
USB="$MNT/GeminiLake-Hackintosh"
EXC=(--exclude installer/download/ --exclude installer/18A391/ --exclude '*.dmg')

case "${1:-status}" in
  push)
    mkdir -p "$USB"
    # FAT32: sem permissões/donos/links; --modify-window por causa da resolução de 2 s
    rsync -rt --modify-window=2 --delete "${EXC[@]}" "$LOCAL/" "$USB/"
    git -C "$USB" config core.filemode false
    sync; echo "push OK -> $USB ($(git -C "$USB" log --oneline -1))";;
  pull)
    [ -d "$USB/.git" ] || { echo "Projeto não existe no pendrive."; exit 1; }
    git -C "$LOCAL" status --porcelain | grep -q . && { echo "Há alterações locais não commitadas; commite antes do pull."; exit 1; }
    rsync -rt --modify-window=2 --delete "${EXC[@]}" --exclude backups/ "$USB/" "$LOCAL/"
    rsync -rt --modify-window=2 "$USB/backups/" "$LOCAL/backups/" 2>/dev/null || true
    chmod +x "$LOCAL"/scripts/*.sh "$LOCAL"/scripts/*.py
    echo "pull OK <- $USB ($(git -C "$LOCAL" log --oneline -1))";;
  status)
    echo "local:    $(git -C "$LOCAL" log --oneline -1)"
    [ -d "$USB/.git" ] && echo "pendrive: $(git -C "$USB" -c core.filemode=false log --oneline -1)" || echo "pendrive: (vazio)";;
  *) echo "uso: $0 push|pull|status"; exit 1;;
esac
