#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Test di colorize_tags: colora i tag senza alterare il testo ne' il comando.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT/lib/common.sh"

n=0
pass()  { n=$((n + 1)); echo "  ok: $1"; }
fail()  { echo "FAIL: $*" >&2; exit 1; }
strip() { sed $'s/\033\\[[0-9;]*m//g'; }          # toglie i codici ANSI

in='[WEB][sqli] Titolo ::: nmap <IP>'
out="$(printf '%s\n' "$in" | colorize_tags)"
[[ "$out" == *$'\033['* ]]                       || fail "nessun colore applicato"
[[ "$(printf '%s' "$out" | strip)" == "$in" ]]   || fail "il testo cambia oltre ai colori"
pass "colorize_tags colora senza alterare il testo"

[[ "${out#*:::}" == "${in#*:::}" ]]              || fail "colorata anche la parte comando"
pass "il comando dopo ':::' resta intatto"

a="$(printf '[web] x ::: c\n' | colorize_tags)"
b="$(printf '[WEB] x ::: c\n' | colorize_tags)"
[[ "${a%%m*}" == "${b%%m*}" ]]                   || fail "[web] e [WEB] hanno colori diversi"
pass "stesso tag (maiuscolo o minuscolo) = stesso colore"

[[ "$(printf '%s\n' "$in" | NO_COLOR=1 colorize_tags)" == "$in" ]] || fail "NO_COLOR non disattiva i colori"
pass "NO_COLOR disattiva i colori"

[[ "$(printf 'Senza tag ::: echo\n' | colorize_tags)" == 'Senza tag ::: echo' ]] || fail "riga senza tag alterata"
pass "le righe senza tag passano invariate"

echo "OK: colori ($n controlli)"
