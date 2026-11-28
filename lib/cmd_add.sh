# SPDX-License-Identifier: GPL-3.0-or-later
# lib/cmd_add.sh — aggiunge "[TAG][TAG] Descrizione ::: comando" con validazione e conferma

cmd_add() {
  load_cmd check
  local file desc cmd tag prefix hint line ans
  file="$(sharmory_data_file)"

  if (( $# == 2 )); then
    desc="$1"; cmd="$2"
  elif (( $# == 0 )); then
    hint="$(tag_hint "$file")"
    [[ -z "$hint" ]] || printf 'Tag esistenti: %s\n' "$hint"
    read -r -e -p "Tag (es. windows,privesc) [Invio per omettere]: " tag
    prefix="$(tags_to_prefix "$tag")" || die "tag non valido"
    read -r -e -p "Descrizione: " desc
    read -r -e -p "Comando: " cmd
    desc="$(trim "$desc")"
    [[ -n "$desc" ]] || die "descrizione vuota"
    desc="${prefix:+$prefix }$desc"
  else
    echo "Uso: sharmory add [DESCRIZIONE COMANDO]" >&2
    return 2
  fi

  desc="$(trim "$desc")"; cmd="$(trim "$cmd")"
  [[ "$desc" != *":::"* ]] || die "la descrizione non può contenere ':::'"

  line="$desc ::: $cmd"
  printf '\nRiga candidata:\n  %s\n\n' "$line"
  printf '%s\n' "$line" | cmd_check -q - || die "validazione fallita: non ho scritto nulla"

  if [[ -f "$file" ]] && grep -Fxq -- "$line" "$file"; then
    echo "Riga già presente in $file: niente da fare."; return 0
  fi

  read -r -p "Aggiungere a $file? [y/N] " ans
  [[ "$ans" =~ ^[yYsS]$ ]] || { echo "Annullato."; return 0; }

  backup_data "$file"
  {
    if [[ -s "$file" ]]; then
      cat -- "$file"
      [[ -z "$(tail -c1 -- "$file")" ]] || printf '\n'
    fi
    printf '%s\n' "$line"
  } | atomic_replace "$file"
  echo "Aggiunto."

  ( cmd_check "$file" ) || true
}
