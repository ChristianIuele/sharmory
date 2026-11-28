# SPDX-License-Identifier: GPL-3.0-or-later
# lib/cmd_check.sh — valida il file degli snippet (o stdin con "-")
# Exit: 0 = nessun errore (gli avvisi non bloccano) | 1 = errori | 2 = file illeggibile

cmd_check() {
  local quiet=0
  if [[ "${1:-}" == "-q" ]]; then quiet=1; shift; fi
  local src="${1:-$(sharmory_data_file)}"

  # Copia temporanea: stdin si legge una volta sola, ma facciamo due passate.
  # trap con virgolette DOPPIE: $tmp si espande ora, non all'uscita.
  local tmp
  tmp="$(mktemp)"
  trap "rm -f '$tmp'" EXIT
  if [[ "$src" == "-" ]]; then
    cat > "$tmp"
  else
    [[ -r "$src" ]] || { echo "sharmory: non riesco a leggere $src" >&2; return 2; }
    cp -- "$src" "$tmp"
  fi

  # Passata 1: caratteri di controllo (\r da file CRLF, ESC...): TAB escluso.
  local ctl_errors=0 n
  while IFS= read -r n; do
    echo "ERRORE riga $n: carattere di controllo (CR/ESC/...) — verrebbe digitato come tasto"
    ctl_errors=$((ctl_errors + 1))
  done < <(grep -nP '[\x01-\x08\x0B-\x1F\x7F]' "$tmp" | cut -d: -f1 || true)

  # Passata 2: struttura e avvisi
  local awk_rc=0
  awk -v quiet="$quiet" -v ctl_errors="$ctl_errors" -v maxtitle="${SHARMORY_MAX_TITLE:-90}" "$AWK_TAGLIB"'
    function err(n, m)  { printf "ERRORE riga %d: %s\n", n, m; e++ }
    function warn(n, m) { printf "AVVISO riga %d: %s\n", n, m; w++ }

    /^[[:space:]]*(#|$)/ { next }

    {
      valid++
      i = index($0, ":::")
      if (!i) { err(NR, "separatore \":::\" mancante"); next }

      d = substr($0, 1, i - 1);  c = substr($0, i + 3)
      sub(/^[[:space:]]+/, "", d); sub(/[[:space:]]+$/, "", d)
      sub(/^[[:space:]]+/, "", c); sub(/[[:space:]]+$/, "", c)

      if (d == "") err(NR, "descrizione vuota")
      if (c == "") err(NR, "comando vuoto")
      if (d == "" || c == "") next

      if (d in sd) warn(NR, "descrizione duplicata (già alla riga " sd[d] ")"); else sd[d] = NR
      if (c in sc) warn(NR, "comando duplicato (già alla riga " sc[c] ")");     else sc[c] = NR

      # Titolo troppo lungo: nel popup viene troncato (mawk conta byte, non caratteri)
      tlen = length(d)
      if (tlen > maxtitle + 0) warn(NR, "titolo di " tlen " caratteri (soglia " maxtitle "): sarà troncato nel popup")

      # Tag: maiuscolo, senza ripetizioni, e niente parentesi iniziali che non siano tag
      split("", tg)
      nt = parse_tags(d, tg)
      split("", seen)
      for (k = 1; k <= nt; k++) {
        u = toupper(tg[k])
        if (tg[k] != u) warn(NR, "tag [" tg[k] "] non in maiuscolo (convenzione: [" u "])")
        if (u in seen) warn(NR, "tag [" u "] ripetuto nella stessa riga"); else seen[u] = 1
      }
      if (substr(TITLE_REST, 1, 1) == "[") warn(NR, "parentesi quadre iniziali che non formano un tag valido (ammessi: lettere, cifre, _ . + -)")

      # Euristica: apici dispari = probabile quote non chiusa (può dare falsi allarmi)
      t = c; sq = gsub("\047", "", t)
      t = c; dq = gsub("\"",   "", t)
      if (sq % 2) warn(NR, "numero dispari di apici singoli (quote non chiusa?)")
      if (dq % 2) warn(NR, "numero dispari di apici doppi (quote non chiusa?)")
    }

    END {
      total_errors = e + ctl_errors
      if (!quiet) printf "%d righe controllate: %d errori, %d avvisi\n", valid, total_errors, w + 0
      exit (total_errors > 0)
    }
  ' "$tmp" || awk_rc=$?

  (( ctl_errors == 0 && awk_rc == 0 )) || return 1
}
