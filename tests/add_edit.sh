#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Test di add/edit con i tag: i prompt sono pilotati da stdin (nessuna tastiera).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/bin/sharmory"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export SHARMORY_FILE="$WORK/snippets.txt"       # mai i tuoi dati veri
export XDG_STATE_HOME="$WORK/state"
export SHARMORY_NO_TTY_OK=1                      # edit accetta stdin non interattivo
: > "$SHARMORY_FILE"

n=0
pass() { n=$((n + 1)); echo "  ok: $1"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
has()  { grep -Fxq -- "$1" "$SHARMORY_FILE"; }
same() { cmp -s "$WORK/prima.txt" "$SHARMORY_FILE"; }

# --- add ---
printf 'windows,privesc\nEscalation\nwhoami /priv\ny\n' | "$S" add >/dev/null || fail "add fallito"
has '[WINDOWS][PRIVESC] Escalation ::: whoami /priv' || fail "add: tag non normalizzati"
pass "add: windows,privesc -> [WINDOWS][PRIVESC]"

out="$(printf '\nSenza\necho x\ny\n' | "$S" add 2>&1)" || fail "add senza tag fallito"
has 'Senza ::: echo x' || fail "add senza tag: riga errata"
[[ "$out" == *"Tag esistenti: PRIVESC(1) WINDOWS(1)"* ]] || fail "add: manca l'elenco dei tag: $out"
pass "add senza tag, con elenco dei tag esistenti"

cp "$SHARMORY_FILE" "$WORK/prima.txt"
if printf 'ok,bad!\nT\necho y\ny\n' | "$S" add >/dev/null 2>&1; then fail "add: tag non valido accettato"; fi
same || fail "add: file modificato con un tag non valido"
pass "add rifiuta un tag non valido senza scrivere"

# --- edit ---
printf 'web\nNuovo titolo\necho nuovo\ny\n' | "$S" edit Escalation >/dev/null || fail "edit fallito"
has '[WEB] Nuovo titolo ::: echo nuovo' || fail "edit: riga non aggiornata"
! has '[WINDOWS][PRIVESC] Escalation ::: whoami /priv' || fail "edit: vecchia riga ancora presente"
pass "edit cambia tag, titolo e comando"

cp "$SHARMORY_FILE" "$WORK/prima.txt"
if printf 'bad!\nT\necho y\ny\n' | "$S" edit Nuovo >/dev/null 2>&1; then fail "edit: tag non valido accettato"; fi
same || fail "edit: file modificato con un tag non valido"
pass "edit rifiuta un tag non valido senza scrivere"

if printf 'web\n\necho y\ny\n' | "$S" edit Nuovo >/dev/null 2>&1; then fail "edit: descrizione vuota accettata"; fi
same || fail "edit: file modificato con descrizione vuota"
pass "edit rifiuta la descrizione vuota"

echo "OK: add/edit con i tag ($n controlli)"
