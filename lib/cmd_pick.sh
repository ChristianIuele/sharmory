# lib/cmd_pick.sh — selettore fzf in popup tmux + iniezione senza Enter

cmd_pick() {
  export SHARMORY_UI=tmux                   # die() avvisa nella status bar
  local pane="${1:-}" file selected cmd
  file="$(sharmory_data_file)"

  [[ -r "$file" ]]               || die "non riesco a leggere $file"
  command -v fzf-tmux >/dev/null || die "fzf-tmux mancante (sudo apt install fzf)"
  [[ -n "$pane" ]] || pane="$(tmux display-message -p '#{pane_id}')"

  # `local` separato dall'assegnazione: così `|| return 0` vede l'exit code di
  # fzf (Esc / Ctrl-C = non è un errore) e non quello di `local`.
  selected="$(
    active_lines "$file" \
      | fzf-tmux -p 80%,60% \
          --reverse \
          --prompt 'sharmory> ' \
          --delimiter ':::' \
          --with-nth 1 \
          --exact \
          --preview 'printf "%s\n" {2..}' \
          --preview-window 'down,4,wrap'
  )" || return 0

  cmd="$(printf '%s\n' "$selected" | extract_cmd)"
  [[ -n "$cmd" ]] || die "riga selezionata senza comando valido"
  inject_to_pane "$pane" "$cmd" || die "comando vuoto dopo la sanificazione"
}
