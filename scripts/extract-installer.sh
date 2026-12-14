#!/bin/bash
# Extrai InstallESD.dmg, BaseSystem.dmg e BaseSystem.chunklist de uma imagem do
# "Install macOS Mojave.app" e só aceita se forem EXATAMENTE os arquivos do 10.14.0 (18A391).
#     bash scripts/extract-installer.sh <imagem.dmg> [dir-saida]
# Não precisa de root. Requer 7z (7-Zip >= 21, lê DMG + HFS+).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMG="${1:?uso: $0 <imagem.dmg> [dir-saida]}"
OUT="${2:-$ROOT/installer/18A391}"
SUMS="$ROOT/installer/mojave-18A391.sha256"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/glkx.XXXXXX")"; trap 'rm -rf "$TMP"' EXIT

echo "== Conteúdo da imagem"
7z l -ba "$IMG" > "$TMP/list.txt" || { echo "7z não conseguiu ler $IMG"; exit 1; }
grep -E 'SharedSupport/(InstallESD\.dmg|BaseSystem\.dmg|BaseSystem\.chunklist)$|Info\.plist$' "$TMP/list.txt" | grep -v '/Contents/Resources/' | head -20

mkdir -p "$OUT"
for f in InstallESD.dmg BaseSystem.dmg BaseSystem.chunklist; do
  p=$(awk '{ $1=$2=$3=$4=$5=""; sub(/^ +/,""); print }' "$TMP/list.txt" | grep -E "Contents/SharedSupport/$f\$" | head -1)
  [ -n "$p" ] || { echo "Não encontrado na imagem: SharedSupport/$f"; exit 1; }
  echo "== Extraindo $p"
  7z e -y -o"$OUT" "$IMG" "$p" >/dev/null
done

# Versão declarada pelo instalador (InstallInfo.plist / Info.plist do app), só informativa
ip=$(awk '{ $1=$2=$3=$4=$5=""; sub(/^ +/,""); print }' "$TMP/list.txt" | grep -E 'Install macOS Mojave\.app/Contents/Info\.plist$' | head -1 || true)
if [ -n "$ip" ]; then 7z e -y -o"$TMP" "$IMG" "$ip" >/dev/null && \
  python3 -I -c 'import plistlib,sys;p=plistlib.load(open(sys.argv[1],"rb"));print("App:",p.get("CFBundleShortVersionString"),p.get("DTPlatformBuild",""))' "$TMP/Info.plist" || true; fi

echo "== Verificando SHA256 contra 18A391"
if (cd "$OUT" && sha256sum -c "$SUMS"); then
  echo "OK: arquivos idênticos aos do 10.14.0 (18A391). Pasta: $OUT"
else
  echo "FALHA: não são os arquivos do 18A391. NÃO use esta imagem."; exit 2
fi
