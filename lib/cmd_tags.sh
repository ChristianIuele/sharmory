# lib/cmd_tags.sh — elenca i tag usati e quante volte
# "Tag" = i gruppi [XXX] iniziali del titolo: [WEB] oppure [WEB][SQLI] oppure [WEB] [SQLI]

cmd_tags() {
  local file
  file="$(sharmory_data_file)"
  [[ -r "$file" ]] || die "non riesco a leggere $file"

  active_lines "$file" | awk '
    {
      total++
      i = index($0, ":::")
      t = (i ? substr($0, 1, i - 1) : $0)
      sub(/^[[:space:]]+/, "", t)

      found = 0
      # Consuma i gruppi [TAG] iniziali, anche più di uno
      while (match(t, /^\[[A-Za-z0-9_.+-]+\]/)) {
        cnt[substr(t, 2, RLENGTH - 2)]++
        t = substr(t, RLENGTH + 1)
        sub(/^[[:space:]]+/, "", t)
        found = 1
      }
      if (!found) untagged++
    }
    END {
      # Ordina per conteggio decrescente, poi per nome. I tag sono contati COME
      # SCRITTI: se esistono [Web] e [WEB] li vedi separati, ed è proprio utile.
      sorter = "sort -k1,1nr -k2,2"
      for (tag in cnt) { printf "%4d  %s\n", cnt[tag], tag | sorter; ntags++ }
      close(sorter)
      if (untagged) printf "%4d  (senza tag)\n", untagged
      printf "\n%d snippet, %d tag distinti\n", total, ntags
    }
  '
}
