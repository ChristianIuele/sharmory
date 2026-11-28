# SPDX-License-Identifier: GPL-3.0-or-later
# lib/cmd_open.sh — apre l'intero file nell'editor; salva SOLO se la validazione passa

cmd_open() {
  load_cmd check
  local file editor work ans
  file="$(sharmory_data_file)"
  [[ -f "$file" ]] || die "file $file inesistente (crealo con: sharmory add)"
  editor="${VISUAL:-${EDITOR:-nano}}"

  # Si lavora su una COPIA: il file vero cambia solo a validazione superata
  work="$(mktemp)"
  trap "rm -f '$work'" EXIT
  cp -- "$file" "$work"

  while true; do
    # $editor SENZA virgolette: con EDITOR="code --wait" deve espandersi in due parole
    # shellcheck disable=SC2086
    $editor "$work" || die "l'editor è uscito con errore: file NON modificato"
    if cmp -s -- "$file" "$work"; then echo "Nessuna modifica."; return 0; fi
    # subshell: cmd_check imposta un suo trap EXIT che sostituirebbe il nostro
    if ( cmd_check "$work" ); then break; fi
    read -r -p "Il file ha errori. [E]dita ancora / [q]uit senza salvare: " ans
    if [[ "$ans" =~ ^[qQ]$ ]]; then echo "Scartato: il file originale è intatto."; return 0; fi
  done

  backup_data "$file"
  atomic_replace "$file" < "$work"
  echo "Salvato."
}
