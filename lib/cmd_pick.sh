# lib/cmd_pick.sh — selettore fzf in popup tmux + iniezione senza Enter

cmd_pick() {
  export SHARMORY_UI=tmux                   # die() avvisa nella status bar
  local pane="${1:-}" file selected cmd self
  file="$(sharmory_data_file)"
  self="$SHARMORY_ROOT/bin/sharmory"        # percorso reale della repo (non del symlink)

  [[ -r "$file" ]]               || die "non riesco a leggere $file"
  command -v fzf-tmux >/dev/null || die "fzf-tmux mancante (sudo apt install fzf)"
  [[ -n "$pane" ]] || pane="$(tmux display-message -p '#{pane_id}')"

  # Ctrl-/ (o alt-/ se il terminale intercetta Ctrl-/) alterna la vista:
  #   1    = solo il titolo (default)
  #   1..  = titolo + comando
  # In fzf i campi nascosti non sono ricercabili: l'unico modo per cercare nel
  # comando è mostrarlo. Con più espressioni separate da | l'azione le percorre in ciclo.
  selected="$(
    active_lines "$file" \
      | fzf-tmux -p 80%,60% \
          --reverse \
          --prompt 'sharmory> ' \
          --delimiter ':::' \
          --with-nth 1 \
          --exact \
          --header '^/ (o alt-/): cerca anche nel comando' \
          --bind 'ctrl-/:change-with-nth(1..|1),alt-/:change-with-nth(1..|1)' \
          --preview "$self _preview {}" \
          --preview-window 'down,4,wrap'
  )" || return 0

  cmd="$(printf '%s\n' "$selected" | extract_cmd)"
  [[ -n "$cmd" ]] || die "riga selezionata senza comando valido"
  inject_to_pane "$pane" "$cmd" || die "comando vuoto dopo la sanificazione"
}
