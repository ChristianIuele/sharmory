#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Controllo di sintassi (bash -n) su tutti gli script. Blocca i commit rotti.
# shellcheck, se installato, è consultivo: stampa gli avvisi ma non blocca.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
files=("$ROOT"/bin/* "$ROOT"/lib/*.sh "$ROOT"/tests/*.sh)

fail=0
for f in "${files[@]}"; do
  bash -n "$f" || { echo "SINTASSI KO: $f" >&2; fail=1; }
done
(( fail == 0 )) || exit 1

if command -v shellcheck >/dev/null; then
  shellcheck -x "${files[@]}" || echo "(shellcheck: avvisi qui sopra, non bloccanti)"
fi
echo "OK: sintassi di ${#files[@]} file"
