# lib/cmd_rm.sh — rimuove uno snippet in modo sicuro
# Uso: sharmory rm            (selezione interattiva con fzf)
#      sharmory rm PATTERN    (testo letterale, non regex)

cmd_rm() {
  local file target ans new before after rc=0
  (( $# <= 1 )) || { echo "Uso: sharmory rm [PATTERN]" >&2; return 2; }
  file="$(sharmory_data_file)"
  [[ -s "$file" ]] || die "file $file vuoto o inesistente"

  target="$(select_snippet "$file" "${1:-}")" || rc=$?
  case $rc in 0) ;; 3) echo "Annullato."; return 0 ;; *) return "$rc" ;; esac

  [[ -n "${target:-}" ]] || { echo "Annullato."; return 0; }

  # --- Anteprima e conferma ---
  printf '\nSnippet selezionato per la rimozione:\n  %s\n\n' "$target"
  read -r -p "Rimuovere da $file? [y/N] " ans
  [[ "$ans" =~ ^[yYsS]$ ]] || { echo "Annullato."; return 0; }

  # --- Rimozione ---
  new="$(mktemp)"
  trap "rm -f '$new'" EXIT
  # ENVIRON e non `awk -v`: -v interpreta le sequenze di escape (\n diventa un
  # newline vero), il confronto falliva e il vecchio rm dichiarava successo
  # senza aver rimosso nulla. ENVIRON passa il valore byte per byte.
  # Rimuove solo la PRIMA riga identica (!done).
  T="$target" awk 'BEGIN { t = ENVIRON["T"] } !done && $0 == t { done = 1; next } { print }' "$file" > "$new"

  # Verifica invece di fidarsi: deve essere sparita esattamente UNA riga
  before="$(awk 'END { print NR }' "$file")"
  after="$(awk 'END { print NR }' "$new")"
  (( before - after == 1 )) || die "rimozione non riuscita (righe: $before -> $after): file NON modificato"

  backup_data "$file"
  atomic_replace "$file" < "$new"
  echo "[+] Snippet rimosso."

  ( cmd_check "$file" ) || true
}

cmd_remove() { cmd_rm "$@"; }                   # alias: compatibilità col vecchio nome
