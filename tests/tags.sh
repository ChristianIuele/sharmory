#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Test dei tag: funzioni di libreria (normalizzazione, parsing), comando tags, avvisi di check.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/bin/sharmory"
# shellcheck source=../lib/common.sh
source "$ROOT/lib/common.sh"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export SHARMORY_FILE="$WORK/snippets.txt"       # mai i tuoi dati veri
export XDG_STATE_HOME="$WORK/state"

n=0
pass() { n=$((n + 1)); echo "  ok: $1"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
eq()   { [[ "$1" == "$2" ]] || fail "$3: atteso '$2', ottenuto '$1'"; }

# --- tags_to_prefix: normalizzazione dell'input ---
eq "$(tags_to_prefix 'windows,privesc')" '[WINDOWS][PRIVESC]' "virgola"
eq "$(tags_to_prefix 'windows privesc')" '[WINDOWS][PRIVESC]' "spazio"
eq "$(tags_to_prefix '[Web][SQLi]')"     '[WEB][SQLI]'        "parentesi"
eq "$(tags_to_prefix 'web, WEB web')"    '[WEB]'              "doppioni"
eq "$(tags_to_prefix '')"                ''                   "vuoto"
pass "tags_to_prefix normalizza (maiuscolo, separatori, parentesi, doppioni)"

if tags_to_prefix 'ok,tag!' >/dev/null 2>&1; then fail "tags_to_prefix: tag non valido accettato"; fi
pass "tags_to_prefix rifiuta i caratteri non ammessi"

# --- split_title: titolo -> tag + testo (anche per i titoli legacy) ---
split_title '[WINDOWS][PRIVESC] Escalation'
eq "$TITLE_TAGS" 'WINDOWS,PRIVESC' "split: tag"
eq "$TITLE_TEXT" 'Escalation'      "split: testo"
split_title '[A] [B]   Spazi'
eq "$TITLE_TAGS" 'A,B'   "split: spazi tra i tag"
eq "$TITLE_TEXT" 'Spazi' "split: testo dopo gli spazi"
split_title 'Senza tag'
eq "$TITLE_TAGS" ''          "split: nessun tag"
eq "$TITLE_TEXT" 'Senza tag' "split: titolo intatto"
split_title '[Web Shell] legacy'
eq "$TITLE_TAGS" ''                  "split: parentesi non valida"
eq "$TITLE_TEXT" '[Web Shell] legacy' "split: testo conservato"
pass "split_title separa tag e testo"

# --- tag_hint e tags su un file con tag multipli ---
cat > "$WORK/h.txt" <<'EOT'
[WEB][SQLI] uno ::: echo 1
[WEB] due ::: echo 2
Senza tag ::: echo 3
EOT
eq "$(tag_hint "$WORK/h.txt")" 'WEB(2) SQLI(1)' "tag_hint"
pass "tag_hint elenca i tag dal più usato"

out="$(SHARMORY_FILE="$WORK/h.txt" "$S" tags)"
[[ "$out" == *"3 snippet, 2 tag distinti"* ]] || fail "tags: riepilogo inatteso: $out"
[[ "$out" == *"2  WEB"* ]]                    || fail "tags: WEB dovrebbe valere 2"
[[ "$out" == *"1  (senza tag)"* ]]            || fail "tags: manca il conteggio senza tag"
pass "tags conta i tag multipli e le righe senza tag"

# --- check: avvisi sui tag ---
cat > "$WORK/bad.txt" <<'EOT'
[recon] minuscolo ::: echo a
[WEB][web] ripetuto ::: echo b
[Web Shell] bracket non valida ::: echo c
EOT
out="$("$S" check "$WORK/bad.txt" 2>&1)" || true
[[ "$out" == *"non in maiuscolo"* ]]            || fail "check: manca l'avviso sul tag minuscolo"
[[ "$out" == *"ripetuto nella stessa riga"* ]]  || fail "check: manca l'avviso sul tag ripetuto"
[[ "$out" == *"non formano un tag valido"* ]]   || fail "check: manca l'avviso sulla parentesi non valida"
pass "check avvisa su tag minuscoli, ripetuti e parentesi non valide"

out="$("$S" check "$WORK/h.txt" 2>&1)"
[[ "$out" == *"0 errori, 0 avvisi"* ]] || fail "check: un file corretto non deve dare avvisi: $out"
pass "check non avvisa su un file con tag corretti"

echo "OK: tag ($n controlli)"
