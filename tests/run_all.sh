#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Esegue tutti i test: sintassi, operazioni sui dati, vincolo "mai Enter".
set -euo pipefail
cd "$(dirname "$0")"
for t in syntax data_ops tags add_edit colors no_enter; do
  echo "== $t"
  bash "$t.sh"
done
echo "TUTTO OK"
