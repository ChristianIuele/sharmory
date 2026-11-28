# SPDX-License-Identifier: GPL-3.0-or-later
# lib/cmd_tags.sh — elenca i tag usati e quante volte
# Con piu' tag per riga la somma dei conteggi puo' superare il numero di snippet.

cmd_tags() {
  local file
  file="$(sharmory_data_file)"
  [[ -r "$file" ]] || die "non riesco a leggere $file"

  active_lines "$file" | awk "$AWK_TAGLIB"'
    {
      total++
      i = index($0, ":::")
      title = (i ? substr($0, 1, i - 1) : $0)
      split("", tg)
      n = parse_tags(title, tg)
      if (!n) untagged++
      for (k = 1; k <= n; k++) cnt[tg[k]]++
    }
    END {
      # I tag sono contati COME SCRITTI: se esistono [Web] e [WEB] li vedi separati
      sorter = "sort -k1,1nr -k2,2"
      for (tag in cnt) { printf "%4d  %s\n", cnt[tag], tag | sorter; ntags++ }
      close(sorter)
      if (untagged) printf "%4d  (senza tag)\n", untagged
      printf "\n%d snippet, %d tag distinti\n", total, ntags
    }
  '
}
