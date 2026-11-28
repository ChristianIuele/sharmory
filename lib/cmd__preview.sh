# SPDX-License-Identifier: GPL-3.0-or-later
# lib/cmd_preview.sh — uso INTERNO: il riquadro di anteprima di fzf
# fzf passa la riga intera ({}); mostriamo solo il comando, con i <PLACEHOLDER> evidenziati.
cmd__preview() {
  printf '%s\n' "${1:-}" | extract_cmd | highlight_placeholders
}
