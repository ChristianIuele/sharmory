#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Installa sharmory come symlink in ~/.local/bin. Non modifica nessun file di configurazione.
# Uso: ./install.sh | ./install.sh --uninstall      (PREFIX_BIN=<cartella> per cambiare destinazione)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
DEST_DIR="${PREFIX_BIN:-$HOME/.local/bin}"
DEST="$DEST_DIR/sharmory"

if [[ "${1:-}" == "--uninstall" ]]; then
  if [[ -L "$DEST" ]]; then rm -- "$DEST"; echo "Rimosso: $DEST"
  else echo "Niente da rimuovere: $DEST non e' un symlink"; fi
  exit 0
fi

missing=0
for dep in tmux fzf fzf-tmux awk sed grep; do
  command -v "$dep" >/dev/null || { echo "Manca: $dep" >&2; missing=1; }
done
(( BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 4) )) \
  || { echo "Serve bash >= 4.4" >&2; missing=1; }
(( missing == 0 )) || exit 1

ver="$(tmux -V | grep -oE '[0-9]+\.[0-9]+' | head -n1)"
if [[ "$(printf '%s\n' 3.2 "$ver" | sort -V | head -n1)" != "3.2" ]]; then
  echo "Attenzione: tmux $ver < 3.2, il popup non e' disponibile." >&2
fi

mkdir -p "$DEST_DIR"
if [[ -e "$DEST" && ! -L "$DEST" ]]; then
  echo "$DEST esiste e non e' un symlink: non lo tocco." >&2; exit 1
fi
ln -sfn "$ROOT/bin/sharmory" "$DEST"
echo "Installato: $DEST -> $ROOT/bin/sharmory"
case ":$PATH:" in *":$DEST_DIR:"*) ;; *) echo "Nota: $DEST_DIR non e' nel PATH." ;; esac

cat <<MSG

Prossimi passi (a mano: nessun tuo file viene modificato):
  1. Binding tmux: aggiungi a ~/.tmux.conf la riga in $ROOT/contrib/tmux.conf
     poi ricarica con: tmux source-file ~/.tmux.conf
  2. Dati di esempio:
     mkdir -p ~/.config/sharmory && cp $ROOT/examples/snippets.example.txt ~/.config/sharmory/snippets.txt
MSG
