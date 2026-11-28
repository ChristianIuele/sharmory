# SPDX-License-Identifier: GPL-3.0-or-later
# lib/cmd_edit.sh — modifica uno snippet: tre prompt come add (Tag, Descrizione, Comando)

cmd_edit() {
  load_cmd check
  local file old full cmd tags prefix desc hint newline ans new before after rc=0
  (( $# <= 1 )) || { echo "Uso: sharmory edit [PATTERN]" >&2; return 2; }
  # Senza terminale i valori precompilati (read -i) non funzionano.
  # SHARMORY_NO_TTY_OK=1 serve solo ai test, che pilotano i prompt da stdin.
  [[ -t 0 || -n "${SHARMORY_NO_TTY_OK:-}" ]] \
    || die "edit richiede un terminale interattivo (per modifiche non interattive: sharmory open)"
  file="$(sharmory_data_file)"
  [[ -s "$file" ]] || die "file $file vuoto o inesistente"

  old="$(select_snippet "$file" "${1:-}")" || rc=$?
  case $rc in 0) ;; 3) echo "Annullato."; return 0 ;; *) return "$rc" ;; esac
  [[ "$old" == *":::"* ]] || die "la riga selezionata non ha ':::': correggila con 'sharmory open'"

  full="$(trim "${old%%:::*}")"
  cmd="$(trim "${old#*:::}")"
  split_title "$full"                         # imposta TITLE_TAGS ("A,B") e TITLE_TEXT

  hint="$(tag_hint "$file")"
  [[ -z "$hint" ]] || printf 'Tag esistenti: %s\n' "$hint"
  read -r -e -p "Tag: "         -i "$TITLE_TAGS" tags
  prefix="$(tags_to_prefix "$tags")" || die "tag non valido: file NON modificato"
  read -r -e -p "Descrizione: " -i "$TITLE_TEXT" desc
  read -r -e -p "Comando: "     -i "$cmd"        cmd
  desc="$(trim "$desc")"; cmd="$(trim "$cmd")"
  [[ -n "$desc" ]] || die "descrizione vuota: file NON modificato"
  [[ "$desc" != *":::"* ]] || die "la descrizione non può contenere ':::'"

  newline="${prefix:+$prefix }$desc ::: $cmd"
  [[ "$newline" != "$old" ]] || { echo "Nessuna modifica."; return 0; }

  printf '\nPrima:\n  %s\nDopo:\n  %s\n\n' "$old" "$newline"
  printf '%s\n' "$newline" | cmd_check -q - || die "validazione fallita: file NON modificato"
  if grep -Fxq -- "$newline" "$file"; then die "esiste già una riga identica: file NON modificato"; fi

  read -r -p "Applicare la modifica? [y/N] " ans
  [[ "$ans" =~ ^[yYsS]$ ]] || { echo "Annullato."; return 0; }

  new="$(mktemp)"
  trap "rm -f '$new'" EXIT
  O="$old" N="$newline" awk '
    BEGIN { o = ENVIRON["O"]; n = ENVIRON["N"] }
    !done && $0 == o { print n; done = 1; next }
    { print }
  ' "$file" > "$new"

  before="$(awk 'END { print NR }' "$file")"
  after="$(awk 'END { print NR }' "$new")"
  { (( before == after )) && grep -Fxq -- "$newline" "$new"; } \
    || die "modifica non riuscita: file NON modificato"

  backup_data "$file"
  atomic_replace "$file" < "$new"
  echo "[~] Snippet modificato."
  ( cmd_check "$file" ) || true
}
