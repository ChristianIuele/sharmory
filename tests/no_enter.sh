#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Regressione del vincolo di sicurezza: l'iniezione NON deve mai eseguire il comando.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT/lib/common.sh"

SOCK="sharmory-test-$$"                 # server tmux ISOLATO: non tocca le tue sessioni
MARK="$(mktemp -u)"                     # percorso (non creato) usato come prova di esecuzione
fail() { echo "FAIL: $*" >&2; exit 1; }

# Trucco: una funzione shell ha la precedenza su un eseguibile nel PATH. Così
# inject_to_pane (che chiama `tmux`) parla col server di test, senza modificarlo.
# `command` evita la ricorsione infinita.
tmux() { command tmux -L "$SOCK" "$@"; }
cleanup() { tmux kill-server 2>/dev/null || true; rm -f "$MARK"; }
trap cleanup EXIT

tmux new-session -d -s t -x 200 -y 50 'bash --norc --noprofile'
pane="$(tmux display-message -p -t t '#{pane_id}')"
sleep 0.5

# 1) comando semplice: non deve partire
inject_to_pane "$pane" "touch $MARK"
sleep 0.5
[[ ! -e "$MARK" ]] || fail "eseguito senza Enter"

# 2) CONTROLLO POSITIVO: con un Enter vero il pane esegue. Senza questo, un pane
#    morto farebbe passare il test per il motivo sbagliato.
tmux send-keys -t "$pane" Enter
sleep 0.5
[[ -e "$MARK" ]] || fail "controllo positivo: il pane non reagisce, il test non è affidabile"
rm -f "$MARK"

# 3) \r finale (file CRLF) e 4) \n finale: sarebbero Enter se non sanificati
inject_to_pane "$pane" "$(printf 'touch %s\r' "$MARK")"
sleep 0.5; [[ ! -e "$MARK" ]] || fail "CR finale ha eseguito il comando"
tmux send-keys -t "$pane" C-u                       # svuota la riga di comando

inject_to_pane "$pane" "touch $MARK"$'\n'
sleep 0.5; [[ ! -e "$MARK" ]] || fail "LF finale ha eseguito il comando"

echo "OK: nessuna esecuzione senza Enter (3 casi + controllo positivo)"
