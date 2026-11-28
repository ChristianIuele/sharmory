#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Test delle operazioni sui dati: add, rm, open, check, tags, backup, symlink.
# Lavora SOLO su file temporanei: i tuoi dati veri non vengono mai toccati.
# (edit non e' coperto: richiede un terminale interattivo)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/bin/sharmory"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export SHARMORY_FILE="$WORK/snippets.txt"      # sovrascrive qualunque valore del tuo ambiente
export XDG_STATE_HOME="$WORK/state"
: > "$SHARMORY_FILE"

n=0
pass()   { n=$((n + 1)); echo "  ok: $1"; }
fail()   { echo "FAIL: $*" >&2; exit 1; }
has()    { grep -Fxq -- "$1" "$SHARMORY_FILE"; }   # la riga intera e' nel file dati
yes_to() { printf 'y\n' | "$S" "$@"; }             # esegue il comando rispondendo "y" alla conferma

# --- add ---
yes_to add '[T] uno' 'echo uno' >/dev/null || fail "add fallito"
has '[T] uno ::: echo uno'                 || fail "add: riga non scritta"
pass "add scrive la riga"

before="$(wc -l < "$SHARMORY_FILE")"
out="$(yes_to add '[T] uno' 'echo uno' 2>&1)" || fail "add (doppione): exit != 0"
[[ "$out" == *"già presente"* ]]              || fail "add: doppione non segnalato"
[[ "$(wc -l < "$SHARMORY_FILE")" == "$before" ]] || fail "add: doppione scritto"
pass "add rifiuta il doppione esatto"

# Il backslash-n e' il caso che rompeva il vecchio rm (awk -v interpreta gli escape)
yes_to add '[T] due' 'echo a\nb' >/dev/null || fail "add (backslash) fallito"
has '[T] due ::: echo a\nb'                 || fail "add: backslash alterato"
pass "add conserva i backslash"

# --- rm ---
yes_to rm due >/dev/null                    || fail "rm fallito"
! has '[T] due ::: echo a\nb'               || fail "rm: riga con backslash NON rimossa"
has '[T] uno ::: echo uno'                  || fail "rm: ha toccato la riga sbagliata"
pass "rm rimuove la riga con backslash, e solo quella"

if "$S" rm '.*' >/dev/null 2>&1; then fail "rm: il pattern e' letterale, '.*' non deve trovare nulla"; fi
pass "rm tratta il pattern come testo, non come regex"

# --- backup ---
nb="$(find "$XDG_STATE_HOME/sharmory/backups" -type f | wc -l)"
(( nb >= 2 )) || fail "backup: attesi almeno 2 file, trovati $nb"
pass "ogni scrittura crea un backup ($nb file)"

# --- open (editor simulato con sed: nessuna tastiera) ---
VISUAL='' EDITOR='sed -i s/uno/UNO/' "$S" open >/dev/null || fail "open (modifica valida) fallito"
has '[T] UNO ::: echo uno'                                 || fail "open: modifica valida non salvata"
pass "open salva una modifica valida"

cp "$SHARMORY_FILE" "$WORK/prima.txt"
printf 'q\n' | VISUAL='' EDITOR='sed -i s/:::/--/' "$S" open >/dev/null 2>&1 || true
cmp -s "$WORK/prima.txt" "$SHARMORY_FILE" || fail "open: salvato un file con errori"
pass "open scarta una modifica non valida (q)"

if VISUAL='' EDITOR=false "$S" open >/dev/null 2>&1; then fail "open: editor in errore ma exit 0"; fi
cmp -s "$WORK/prima.txt" "$SHARMORY_FILE" || fail "open: file toccato dopo l'errore dell'editor"
pass "open: se l'editor fallisce il file resta intatto"

# --- check ---
printf 'x ::: echo ciao\r\n' > "$WORK/crlf.txt"
if "$S" check -q "$WORK/crlf.txt" >/dev/null 2>&1; then fail "check: CR non rilevato"; fi
pass "check rifiuta i caratteri di controllo (CR)"

out="$(SHARMORY_MAX_TITLE=5 "$S" check "$SHARMORY_FILE" 2>&1)" || true
[[ "$out" == *"soglia 5"* ]] || fail "check: avviso sui titoli lunghi assente"
pass "check avvisa sui titoli oltre la soglia"

# --- tags ---
out="$("$S" tags)"
[[ "$out" == *"1 snippet, 1 tag distinti"* ]] || fail "tags: riepilogo inatteso: $out"
pass "tags conta snippet e tag"

# --- symlink: la scrittura deve attraversarlo, non sostituirlo ---
ln -s "$SHARMORY_FILE" "$WORK/link.txt"
printf 'y\n' | SHARMORY_FILE="$WORK/link.txt" "$S" add '[T] tre' 'echo tre' >/dev/null || fail "add via symlink fallito"
[[ -L "$WORK/link.txt" ]]      || fail "il symlink e' stato sostituito da un file normale"
has '[T] tre ::: echo tre'     || fail "la riga non e' nel file vero dietro il symlink"
pass "la scrittura attraversa il symlink senza romperlo"

echo "OK: operazioni sui dati ($n controlli)"
