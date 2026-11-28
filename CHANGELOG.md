# Changelog

Formato ispirato a [Keep a Changelog](https://keepachangelog.com/it-IT/1.1.0/); versioni secondo [SemVer](https://semver.org/lang/it/).

## [1.0.0] - 2026-11-28
Prima release pubblica.
- Licenza GPL-3.0-or-later, README, `install.sh`, `contrib/tmux.conf`, set di snippet di esempio.

## [0.5.0]
- Tag multipli (`[WINDOWS][PRIVESC]`) con normalizzazione; `add`/`edit` con prompt Tag separato ed elenco dei tag esistenti.
- Tag colorati nel picker (colore stabile per tag, `NO_COLOR` per disattivare).
- Suite di test (`tests/run_all.sh`).

## [0.4.0]
- Comandi caricati a richiesta: un file rotto non ferma gli altri.
- Controllo di sintassi automatico e pre-commit hook (`.githooks/`).

## [0.3.0]
- `Ctrl-/` per cercare anche nel comando; placeholder evidenziati nell'anteprima.
- `sharmory tags`; avviso sui titoli lunghi in `check` (`SHARMORY_MAX_TITLE`).

## [0.2.0]
- Repo unica con entrypoint `sharmory` e sottocomandi (`pick`, `add`, `rm`, `edit`, `open`, `check`).
- Scrittura atomica (anche attraverso symlink) e backup automatici.
- Fix: `rm` non rimuoveva le righe con backslash dichiarando comunque successo; pattern letterale invece di regex; Esc nel selettore.

## [0.1.0]
- Prima versione: script separati (`picker`, `add`, `check`, `remove`).
