# lib/cmd_add.sh — aggiunge "[TAG] Descrizione ::: comando" con validazione e conferma

cmd_add() {
  load_cmd check
  local file desc cmd tag line ans
  file="$(sharmory_data_file)"

  if (( $# == 2 )); then
    desc="$1"; cmd="$2"
  elif (( $# == 0 )); then
    # read -r: nessuna interpretazione dei backslash | -e: editing readline
    read -r -e -p "Tag (es. Web, Linux) [Invio per omettere]: " tag
    read -r -e -p "Descrizione: " desc
    read -r -e -p "Comando: " cmd
    tag="$(trim "$tag")"
    if [[ -n "$tag" ]]; then
      tag="${tag#\[}"; tag="${tag%\]}"          # accetta anche [Web] digitato per abitudine
      desc="[$tag] $desc"
    fi
  else
    echo "Uso: sharmory add [DESCRIZIONE COMANDO]" >&2
    return 2
  fi

  desc="$(trim "$desc")"; cmd="$(trim "$cmd")"
  [[ "$desc" != *":::"* ]] || die "la descrizione non può contenere ':::'"

  line="$desc ::: $cmd"

  # --- Anteprima + validazione ---
  printf '\nRiga candidata:\n  %s\n\n' "$line"
  printf '%s\n' "$line" | cmd_check -q - || die "validazione fallita: non ho scritto nulla"

  # Duplicato esatto: -F letterale, -x riga intera, -q solo exit code
  if [[ -f "$file" ]] && grep -Fxq -- "$line" "$file"; then
    echo "Riga già presente in $file: niente da fare."; return 0
  fi

  # --- STOP: decisione tua ---
  read -r -p "Aggiungere a $file? [y/N] " ans
  [[ "$ans" =~ ^[yYsS]$ ]] || { echo "Annullato."; return 0; }

  # --- Scrittura: backup, poi nuovo contenuto = vecchio + riga, sostituito atomicamente ---
  backup_data "$file"
  {
    if [[ -s "$file" ]]; then
      cat -- "$file"
      # Se l'ultimo byte non è "\n", aggiungilo: $(tail -c1) è vuoto solo se lo è
      [[ -z "$(tail -c1 -- "$file")" ]] || printf '\n'
    fi
    printf '%s\n' "$line"
  } | atomic_replace "$file"
  echo "Aggiunto."

  ( cmd_check "$file" ) || true                 # subshell: vedi nota sui trap sotto
}
