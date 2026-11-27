# lib/cmd_rm.sh — rimuove uno snippet in modo sicuro
# Uso: sharmory rm            (selezione interattiva con fzf)
#      sharmory rm PATTERN    (testo letterale, non regex)

cmd_rm() {
  local file query matches target ans new before after
  file="$(sharmory_data_file)"
  [[ -s "$file" ]] || die "file $file vuoto o inesistente"

  # --- Selezione ---
  # `|| true` sulle selezioni fzf: con Esc fzf esce con 130 e, sotto set -e, lo
  # script moriva in silenzio senza stampare "Annullato." (bug del vecchio rm).
  case $# in
    0)
      command -v fzf >/dev/null || die "fzf non installato: passa un pattern come argomento"
      target="$(active_lines "$file" | fzf --height 40% --reverse --border --prompt='Elimina> ')" || true
      ;;
    1)
      query="$1"
      # -F = testo letterale (con la regex, un "[" nella query rompeva la ricerca)
      matches="$(active_lines "$file" | grep -iF -- "$query" || true)"
      [[ -n "$matches" ]] || die "nessuno snippet contiene: '$query'"
      if (( $(printf '%s\n' "$matches" | wc -l) > 1 )); then
        command -v fzf >/dev/null || { printf '%s\n' "$matches" >&2; die "più corrispondenze: sii più specifico"; }
        target="$(printf '%s\n' "$matches" | fzf --height 40% --reverse --border --prompt='Più risultati> ')" || true
      else
        target="$matches"
      fi
      ;;
    *) echo "Uso: sharmory rm [PATTERN]" >&2; return 2 ;;
  esac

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
