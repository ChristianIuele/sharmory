# sharmory

<p align="center"><img src="assets/logo.svg" width="100%" alt="ShArmory"></p>

**L'armeria della tua shell.** Un gestore di snippet per tmux: scegli un comando da un popup `fzf` e finisce nel prompt **senza essere eseguito**. Lo rivedi, completi i `<PLACEHOLDER>` e premi Invio tu.

Nato per studiare e sostenere esami di ethical hacking, dove servono controllo e consapevolezza, ma adatto a qualsiasi comando che non vuoi riscrivere ogni volta.

## Perché è diverso

- **Mai auto-esecuzione.** Il comando viene "digitato" nel prompt, senza Invio. L'invariante è testata automaticamente.
- **Dati in un file di testo**, una riga per snippet, modificabile con qualunque editor.
- **Nessuna dipendenza pesante**: bash, tmux, fzf e i soliti strumenti GNU.
- **Sicuro con i tuoi dati**: validazione prima di ogni scrittura, scrittura atomica e backup automatici.

## Requisiti

Linux con strumenti GNU (testato su Kali), bash ≥ 4.4, tmux ≥ 3.2 (per il popup), fzf recente (testato con 0.74), awk, sed e grep con supporto PCRE (`grep -P`).

## Installazione

```bash
git clone https://github.com/ChristianIuele/sharmory.git
cd sharmory
./install.sh
```

`install.sh` crea solo un symlink in `~/.local/bin` e ti stampa i passi successivi: non modifica nessun tuo file.

1. Aggiungi a `~/.tmux.conf` il binding di [`contrib/tmux.conf`](contrib/tmux.conf), poi ricarica con `tmux source-file ~/.tmux.conf`.
2. Per partire da un set di esempio:
   ```bash
   mkdir -p ~/.config/sharmory
   cp examples/snippets.example.txt ~/.config/sharmory/snippets.txt
   ```

## Formato dei dati

Una riga per snippet: `[TAG][TAG] Titolo ::: comando`

```text
[RECON][NMAP] Scan completo TCP ::: nmap -p- -T4 <IP>
[LINUX] Porte in ascolto ::: ss -tulpn
```

- Il separatore è la **prima** occorrenza di `:::` (il comando può contenerne altre).
- I tag sono i gruppi `[XXX]` iniziali del titolo (lettere, cifre, `_ . + -`), per convenzione in maiuscolo.
- Righe vuote e righe che iniziano con `#` sono ignorate.
- I `<PLACEHOLDER>` sono evidenziati nell'anteprima: sostituiscili tu prima di premere Invio.

## Uso

| Comando | Cosa fa |
|---|---|
| `sharmory pick [PANE_ID]` | popup fzf; il comando scelto finisce nel prompt senza Invio |
| `sharmory add [TITOLO COMANDO]` | aggiunge uno snippet (prompt: tag, titolo, comando) |
| `sharmory edit [PATTERN]` | modifica uno snippet (campi precompilati) |
| `sharmory rm [PATTERN]` | rimuove uno snippet (alias: `remove`) |
| `sharmory open` | apre il file nell'editor e salva solo se la validazione passa |
| `sharmory tags` | elenca i tag e quante volte sono usati |
| `sharmory check [-q] [FILE\|-]` | valida il file (errori e avvisi) |

Nel popup: lo spazio è un AND (`nmap udp`), `!termine` esclude, `^termine` ancora all'inizio, `a | b` è un OR. **Ctrl-/** (o alt-/) cerca anche nel testo del comando.

## Configurazione

Il file dati viene cercato in quest'ordine: `$SHARMORY_FILE`, `~/.config/sharmory/snippets.txt`, `~/.payloads.txt`; se nessuno esiste, viene creato il secondo.

| Variabile | Effetto | Default |
|---|---|---|
| `SHARMORY_FILE` | percorso del file dati | vedi sopra |
| `SHARMORY_MAX_TITLE` | soglia dell'avviso sui titoli lunghi | 90 |
| `SHARMORY_BACKUPS` | quanti backup tenere | 30 |
| `NO_COLOR` | disattiva i tag colorati | |
| `VISUAL` / `EDITOR` | editor per `sharmory open` | nano |
| `XDG_CONFIG_HOME`, `XDG_STATE_HOME` | cartelle di config e di stato (backup in `~/.local/state/sharmory/backups`) | |

## Sicurezza

L'iniezione passa da una sola funzione (`inject_to_pane`) che elimina tutti i caratteri di controllo (CR, LF, ESC...) e usa `tmux send-keys -l`, così nessun contenuto del file può diventare un Invio. `tests/no_enter.sh` lo verifica con un server tmux isolato, con un controllo positivo per essere certo che il test misuri davvero qualcosa.

Uso responsabile: gli esempi sono materiale di studio per laboratori e attività autorizzate. Usali solo su sistemi per cui hai il permesso.

## Sviluppo

```bash
bash tests/run_all.sh                    # sintassi, dati, tag, add/edit, colori, vincolo "mai Invio"
git config core.hooksPath .githooks      # abilita l'hook che blocca i commit con errori di sintassi
```

Ogni comando vive in `lib/cmd_<nome>.sh` e definisce la funzione `cmd_<nome>`: per aggiungerne uno basta creare il file. Le funzioni condivise sono in `lib/common.sh`.

## Licenza

Copyright (C) 2026 chris

Distribuito con licenza **GNU GPL v3 o successiva** (`GPL-3.0-or-later`), vedi [LICENSE](LICENSE). Puoi usarlo, studiarlo, modificarlo e ridistribuirlo, anche a scopo commerciale; le versioni modificate che distribuisci devono restare sotto la stessa licenza, con i sorgenti.
