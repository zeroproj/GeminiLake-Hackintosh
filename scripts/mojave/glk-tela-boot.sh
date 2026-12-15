#!/bin/sh
# GeminiLake-Hackintosh — contorno da tela preta no boot (sessão 4).
# Com o SSDT-PNLF o framebuffer KBL (com GLKFBPatch) não mostra a imagem no primeiro acendimento: tela preta.
# Um ciclo "apagar só a tela" (30 s) + "acender" traz a imagem. Este script espera a janela de login e faz o ciclo.
LOG=/var/log/glk-tela-boot.log
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }
log "inicio (uptime: $(uptime | sed 's/.*up //; s/,.*//'))"
i=0
until pgrep -x loginwindow >/dev/null 2>&1 && pgrep -x WindowServer >/dev/null 2>&1; do
  i=$((i+1)); [ $i -gt 600 ] && { log "desisti: loginwindow nao apareceu"; exit 0; }
  sleep 1
done
log "loginwindow e WindowServer no ar; espero a tela de login ficar pronta"
# Sinal real: loginwindow registra dtDisplayTransitionComplete quando a janela de login termina de aparecer.
i=0
until /usr/bin/log show --last 2m --predicate 'process == "loginwindow" AND eventMessage CONTAINS "dtDisplayTransitionComplete"' 2>/dev/null | grep -q dtDisplayTransitionComplete; do
  i=$((i+1)); [ $i -gt 120 ] && { log "sem sinal do loginwindow em 10 min; faço o ciclo assim mesmo"; break; }
  sleep 5
done
# Medido em 15/12 (sessão 4): o que decide é o tempo com a tela APAGADA, não a espera após o login.
# Apagada 8-10 s: a imagem não volta; 20-25 s: volta (boots de 09:53 e 10:04). Usamos 30 s.
log "tela de login pronta; espero 10 s"
sleep 10
# 15/12 tarde (PNLF + ficha 002): ciclo aos 2 min de boot falhou, aos 5 min funcionou. Espero o boot completar
# pelo menos MIN_UPTIME segundos antes de apagar a tela.
MIN_UPTIME=240
BOOT=$(sysctl -n kern.boottime | sed 's/^{ sec = \([0-9]*\),.*/\1/')
case "$BOOT" in ''|*[!0-9]*) log "kern.boottime ilegivel; sem espera extra"; BOOT=0 ;; esac
while [ $(( $(date +%s) - BOOT )) -lt $MIN_UPTIME ]; do sleep 5; done
log "uptime >= ${MIN_UPTIME} s"
# Um ciclo só: um 2º ciclo apagaria por 30 s a tela que já voltou.
pmset displaysleepnow; log "tela apagada (30 s)"
sleep 30
caffeinate -u -t 3; log "tela acesa"
log "fim"
