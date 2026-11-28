# lib/cmd_edit.sh — modifica uno snippet esistente (titolo e comando precompilati)

cmd_edit() {
  load_cmd check
  local file old desc cmd newline ans new before after rc=0
  (( $# <= 1 )) || { echo "Uso: sharmory edit [PATTERN]" >&2; return 2; }
  [[ -t 0 ]] || die "edit richiede un terminale interattivo (per modifiche non interattive: sharmory open)"
  file="$(sharmory_data_file)"
  [[ -s "$file" ]] || die "file $file vuoto o inesistente"

  old="$(select_snippet "$file" "${1:-}")" || rc=$?
  case $rc in 0) ;; 3) echo "Annullato."; return 0 ;; *) return "$rc" ;; esac
  [[ "$old" == *":::"* ]] || die "la riga selezionata non ha ':::': correggila con 'sharmory open'"

  # Stessa semantica di awk/index(): si spezza alla PRIMA occorrenza di ":::"
  #   ${old%%:::*} = tutto prima della prima occorrenza | ${old#*:::} = tutto dopo
  desc="$(trim "${old%%:::*}")"
  cmd="$(trim "${old#*:::}")"

  # read -e -i: readline con testo PRECOMPILATO che modifichi con le frecce,
  # Ctrl-A/E/K ecc. Così correggi un flag senza riscrivere tutto.
  read -r -e -p "Descrizione: " -i "$desc" desc
  read -r -e -p "Comando: "     -i "$cmd"  cmd
  desc="$(trim "$desc")"; cmd="$(trim "$cmd")"
  [[ "$desc" != *":::"* ]] || die "la descrizione non può contenere ':::'"

  newline="$desc ::: $cmd"
  [[ "$newline" != "$old" ]] || { echo "Nessuna modifica."; return 0; }

  printf '\nPrima:\n  %s\nDopo:\n  %s\n\n' "$old" "$newline"
  printf '%s\n' "$newline" | cmd_check -q - || die "validazione fallita: file NON modificato"
  if grep -Fxq -- "$newline" "$file"; then die "esiste già una riga identica: file NON modificato"; fi

  read -r -p "Applicare la modifica? [y/N] " ans
  [[ "$ans" =~ ^[yYsS]$ ]] || { echo "Annullato."; return 0; }

  # Sostituisce la PRIMA riga identica a $old. ENVIRON e non `awk -v`: stesso
  # motivo del fix di rm (-v interpreta \n e simili).
  new="$(mktemp)"
  trap "rm -f '$new'" EXIT
  O="$old" N="$newline" awk '
    BEGIN { o = ENVIRON["O"]; n = ENVIRON["N"] }
    !done && $0 == o { print n; done = 1; next }
    { print }
  ' "$file" > "$new"

  # Verifica invece di fidarsi: stesso numero di righe E la nuova riga è presente
  before="$(awk 'END { print NR }' "$file")"
  after="$(awk 'END { print NR }' "$new")"
  { (( before == after )) && grep -Fxq -- "$newline" "$new"; } \
    || die "modifica non riuscita: file NON modificato"

  backup_data "$file"
  atomic_replace "$file" < "$new"
  echo "[~] Snippet modificato."
  ( cmd_check "$file" ) || true
}
