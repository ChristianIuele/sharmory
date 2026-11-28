# SPDX-License-Identifier: GPL-3.0-or-later
# lib/common.sh — funzioni condivise. Si include con `source`.
# Non imposta opzioni di shell (set -e ecc.): è compito del chiamante.

# --- Dati -------------------------------------------------------------------
# Risoluzione del file degli snippet, in ordine:
#   1) $SHARMORY_FILE            override esplicito
#   2) ~/.config/sharmory/snippets.txt   (XDG), se esiste
#   3) ~/.payloads.txt           il tuo file attuale (compatibilità)
#   4) il percorso XDG           per i nuovi utenti, dove verrà creato
sharmory_data_file() {
  local xdg="${XDG_CONFIG_HOME:-$HOME/.config}/sharmory/snippets.txt"
  local legacy="$HOME/.payloads.txt"
  if   [[ -n "${SHARMORY_FILE:-}" ]]; then printf '%s\n' "$SHARMORY_FILE"
  elif [[ -e "$xdg" ]];               then printf '%s\n' "$xdg"
  elif [[ -e "$legacy" ]];            then printf '%s\n' "$legacy"
  else                                     printf '%s\n' "$xdg"
  fi
}

# --- Messaggi ---------------------------------------------------------------
# Da `run-shell` lo stderr non si vede: se la UI è tmux, avvisa anche nella status bar.
die() {
  printf 'sharmory: %s\n' "$*" >&2
  if [[ -n "${TMUX:-}" && "${SHARMORY_UI:-}" == tmux ]]; then
    tmux display-message "sharmory: $*" || true
  fi
  exit 1
}

# --- Parsing ----------------------------------------------------------------
# Toglie spazi iniziali e finali (puro bash, nessun processo esterno)
trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# Righe "attive" di un file: niente commenti né righe vuote
active_lines() { grep -Ev '^[[:space:]]*(#|$)' "$1" || true; }

# Da "Titolo ::: comando" (stdin) stampa solo il comando.
# index() trova la PRIMA occorrenza di ":::" (sed è greedy e sbaglierebbe
# se il comando contenesse a sua volta ":::").
extract_cmd() {
  awk '{
    i = index($0, ":::")
    if (i) {
      s = substr($0, i + 3)
      sub(/^[[:space:]]+/, "", s)
      sub(/[[:space:]]+$/, "", s)
      print s
    }
  }'
}

# --- Iniezione: IL punto critico per la sicurezza -----------------------------
# Elimina TUTTI i caratteri di controllo tranne il TAB, newline compreso.
# Con `send-keys -l`, \r e \n verrebbero digitati come Enter = esecuzione.
sanitize_cmd() { LC_ALL=C tr -d '\000-\010\012-\037\177'; }

# L'invariante "mai Enter" vive SOLO qui, ed è coperto da tests/no_enter.sh.
inject_to_pane() {
  local pane="$1" cmd
  cmd="$(printf '%s' "$2" | sanitize_cmd)"
  [[ -n "$cmd" ]] || return 1
  tmux send-keys -t "$pane" -l -- "$cmd"
}

# --- Scrittura sicura dei dati ------------------------------------------------
# XDG_STATE_HOME = stato dell'applicazione (né config né cache): qui i backup.
sharmory_state_dir() { printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/sharmory"; }

# Copia il file dati in backups/ con timestamp e tiene solo gli ultimi N (default 30).
# I dati possono contenere IP e credenziali di lab: umask 077 = leggibili solo da te.
backup_data() {
  local file="$1" dir keep="${SHARMORY_BACKUPS:-30}"
  [[ -s "$file" ]] || return 0                  # niente da salvare se non esiste/è vuoto
  dir="$(sharmory_state_dir)/backups"
  (
    umask 077
    mkdir -p -- "$dir"
    cp -- "$file" "$dir/snippets-$(date +%Y%m%d-%H%M%S-%N).txt"
  )
  # Potatura: i nomi contengono il timestamp, quindi `sort -r` = dal più recente.
  # tail -n +K+1 salta i primi K; xargs -r non esegue nulla se non resta niente.
  printf '%s\n' "$dir"/snippets-*.txt | sort -r | tail -n +"$((keep + 1))" | xargs -r rm --
}

# atomic_replace <destinazione>   (nuovo contenuto su stdin)
#  - readlink -f: se il file dati è un symlink (repo dotfiles) scriviamo ATTRAVERSO
#    il link, senza sostituirlo con un file normale (il bug di `mv` del vecchio rm)
#  - il file temporaneo sta nella STESSA cartella: mv diventa un rename() sullo
#    stesso filesystem, quindi atomico: o vedi il file vecchio o quello nuovo
#  - mantiene i permessi del file originale (600 se nuovo)
atomic_replace() {
  local dest tmp mode
  dest="$(readlink -f -- "$1")"
  mkdir -p -- "$(dirname -- "$dest")"
  mode="$(stat -c %a -- "$dest" 2>/dev/null || echo 600)"
  tmp="$(mktemp "$dest.XXXXXX")"
  cat > "$tmp" || { rm -f -- "$tmp"; return 1; }
  chmod "$mode" "$tmp"
  mv -- "$tmp" "$dest"
}

# select_snippet <file> [PATTERN]
# Stampa la riga scelta. Exit: 0 = scelta | 3 = annullato | 1 = errore (messaggio su stderr)
# Senza PATTERN: fzf su tutte le righe. Con PATTERN: filtro letterale (-F, senza maiuscole);
# una sola corrispondenza = restituita direttamente, più d'una = fzf sul sottoinsieme.
select_snippet() {
  local file="$1" query="${2:-}" pool picked
  pool="$(active_lines "$file")"
  [[ -n "$pool" ]] || { echo "sharmory: nessuno snippet nel file" >&2; return 1; }

  if [[ -n "$query" ]]; then
    pool="$(printf '%s\n' "$pool" | grep -iF -- "$query" || true)"
    [[ -n "$pool" ]] || { echo "sharmory: nessuno snippet contiene: '$query'" >&2; return 1; }
    if (( $(printf '%s\n' "$pool" | wc -l) == 1 )); then
      printf '%s\n' "$pool"; return 0
    fi
  fi

  command -v fzf >/dev/null \
    || { printf '%s\n' "$pool" >&2; echo "sharmory: fzf non installato: sii più specifico" >&2; return 1; }
  # fzf esce !=0 con Esc/Ctrl-C: lo traduciamo nel nostro codice "annullato" (3)
  picked="$(printf '%s\n' "$pool" | fzf --height 40% --reverse --border --prompt='sharmory> ')" || return 3
  printf '%s\n' "$picked"
}

# Evidenzia i placeholder <NOME> in giallo grassetto (ANSI). Serve SOLO alla
# visualizzazione (preview): non entra mai nel comando iniettato.
# L'ESC viene inserito come carattere vero ($'\033'): funziona con qualunque sed.
highlight_placeholders() {
  local esc=$'\033'
  sed -E "s/<[A-Za-z0-9_.-]+>/${esc}[1;33m&${esc}[0m/g"
}

# --- Caricamento dei comandi a richiesta --------------------------------------
# lib/cmd_<nome>.sh definisce la funzione cmd_<nome> (i "-" del nome diventano "_").
# Si carica SOLO il file del comando richiesto: un errore in un altro comando non
# può più fermare questo. I comandi che ne usano altri lo chiamano: load_cmd check
load_cmd() {
  [[ "${1:-}" =~ ^[[:lower:]_][[:lower:][:digit:]_-]*$ ]] \
    || die "comando non valido: '${1:-}' (prova: sharmory help)"
  local fn="cmd_${1//-/_}" file="$SHARMORY_ROOT/lib/cmd_${1//-/_}.sh"
  declare -F "$fn" >/dev/null && return 0            # già caricato
  [[ -f "$file" ]] || die "comando sconosciuto: $1 (prova: sharmory help)"
  # shellcheck source=/dev/null
  source "$file"
}

# --- Tag: UNICA definizione di cosa e' un tag -----------------------------------
# Un tag e' un gruppo [XXX] all'inizio del titolo (anche piu' di uno: [WEB][SQLI]).
# Caratteri ammessi: lettere, cifre, _ . + -
#
# Libreria awk: si antepone a un programma awk con  awk "$AWK_TAGLIB"'...programma...'
# parse_tags(titolo, out): riempie out[1..n] con i tag iniziali e ritorna n;
# il resto del titolo (senza tag) resta nella variabile globale TITLE_REST.
AWK_TAGLIB='
function parse_tags(title, out,    n, t) {
  n = 0; t = title
  sub(/^[[:space:]]+/, "", t)
  while (match(t, /^\[[A-Za-z0-9_.+-]+\]/)) {
    out[++n] = substr(t, 2, RLENGTH - 2)
    t = substr(t, RLENGTH + 1)
    sub(/^[[:space:]]+/, "", t)
  }
  TITLE_REST = t
  return n
}
'

# tags_to_prefix "windows, privesc"  ->  [WINDOWS][PRIVESC]
# Separatori: virgole, spazi o le stesse parentesi quadre. Maiuscolo, senza doppioni.
# Tag non valido: messaggio su stderr e return 1 (niente die: gira in una subshell).
tags_to_prefix() {
  local s="${1:-}" tok out=""
  local -A seen=()
  local -a toks=()
  s="${s//\[/ }"; s="${s//\]/ }"; s="${s//,/ }"
  read -ra toks <<< "$s" || true
  for tok in "${toks[@]}"; do
    [[ "$tok" =~ ^[A-Za-z0-9_.+-]+$ ]] \
      || { echo "tag non valido: '$tok' (ammessi: lettere, cifre, _ . + -)" >&2; return 1; }
    tok="${tok^^}"
    [[ -n "${seen[$tok]:-}" ]] && continue
    seen[$tok]=1
    out+="[$tok]"
  done
  printf '%s' "$out"
}

# split_title "[A][B] Testo"  ->  imposta TITLE_TAGS="A,B" e TITLE_TEXT="Testo"
# Imposta variabili GLOBALI di proposito: chiamata dentro $(...) le perderebbe.
split_title() {
  local t="$1"
  local -a tags=()
  while [[ "$t" =~ ^[[:space:]]*\[([A-Za-z0-9_.+-]+)\][[:space:]]* ]]; do
    tags+=("${BASH_REMATCH[1]}")
    t="${t:${#BASH_REMATCH[0]}}"
  done
  TITLE_TAGS="$(IFS=,; printf '%s' "${tags[*]:-}")"
  TITLE_TEXT="$t"
}

# tag_hint <file>  ->  "PRIVESC(9) WINDOWS(8) ..."  (i tag esistenti, dal piu' usato)
tag_hint() {
  [[ -r "$1" ]] || return 0
  active_lines "$1" | awk "$AWK_TAGLIB"'
    {
      i = index($0, ":::")
      split("", tg)
      n = parse_tags((i ? substr($0, 1, i - 1) : $0), tg)
      for (k = 1; k <= n; k++) cnt[tg[k]]++
    }
    END {
      sorter = "sort -k1,1nr -k2,2"
      for (tag in cnt) printf "%d\t%s(%d)\n", cnt[tag], tag, cnt[tag] | sorter
      close(sorter)
    }
  ' | cut -f2 | paste -sd' ' -
}

# colorize_tags: filtro stdin->stdout. Colora i tag iniziali del titolo con un colore
# STABILE per tag (somma dei codici dei caratteri: [web] e [WEB] hanno lo stesso colore).
# Solo per la visualizzazione nel picker: il comando dopo ":::" non viene toccato.
# NO_COLOR (convenzione no-color.org) la disattiva.
colorize_tags() {
  if [[ -n "${NO_COLOR:-}" ]]; then cat; return; fi
  awk '
    function color(tag,   k, s) {
      s = 0
      for (k = 1; k <= length(tag); k++) s += ord[substr(tag, k, 1)]
      return pal[s % np + 1]
    }
    BEGIN {
      for (k = 32; k < 127; k++) ord[sprintf("%c", k)] = k
      np = split("31 32 34 35 36 91 92 94 95 96", pal, " ")
    }
    {
      i = index($0, ":::")
      if (!i) { print; next }
      rest = substr($0, 1, i - 1); tail = substr($0, i); out = ""
      if (match(rest, /^[[:space:]]+/)) { out = substr(rest, 1, RLENGTH); rest = substr(rest, RLENGTH + 1) }
      while (match(rest, /^\[[A-Za-z0-9_.+-]+\]/)) {
        tag = substr(rest, 2, RLENGTH - 2)
        out = out sprintf("\033[%sm[%s]\033[0m", color(toupper(tag)), tag)
        rest = substr(rest, RLENGTH + 1)
        if (match(rest, /^[[:space:]]+/)) { out = out substr(rest, 1, RLENGTH); rest = substr(rest, RLENGTH + 1) }
      }
      print out rest tail
    }
  '
}
