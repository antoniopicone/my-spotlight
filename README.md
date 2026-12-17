# Spotlight per macOS

**Un launcher rapido e locale per macOS.**<br>
Porting nativo in SwiftUI + AppKit di [omarchy-spotlight](https://github.com/maajix/omarchy-spotlight), localizzato in italiano.

Avvia applicazioni, cambia finestra, cerca file locali, sfoglia la cronologia degli appunti, attiva/disattiva le impostazioni di macOS, ispeziona viste di sistema in tempo reale, fai calcoli, converti unità e valute, crea promemoria ed eventi nel Calendario Apple, cerca sul web o interroga l'AI con schede visive interattive — tutto da un unico pannello flottante traslucido.

![Anteprima Spotlight](preview.png)

## Requisiti

- **macOS 14 (Sonoma)** o successivo (Apple Silicon o Intel)
- Toolchain **Swift 6** (Xcode Command Line Tools — nessuna dipendenza esterna a runtime)

## Compilazione e installazione

```bash
# Esegui i test unitari
swift test

# Compila il bundle release ./dist/Spotlight.app
./scripts/build-app.sh

# Oppure compila e installa direttamente in /Applications/Spotlight.app
./scripts/build-app.sh --install
```

Avvia `./dist/Spotlight.app` (oppure `/Applications/Spotlight.app`). Spotlight rimane nella barra dei menu di macOS e si apre ovunque con **⌥ Spazio** (Opzione + Spazio) come scorciatoia predefinita.

Al primo avvio appare il tour iniziale in 3 passaggi per scegliere la scorciatoia globale (`⌥ Spazio`, `⌃ Spazio`, `⌘ ⇧ Spazio` o qualsiasi combinazione personalizzata nelle Impostazioni) e le fonti locali. Cerca `impostazioni di spotlight` oppure premi `⌘,` mentre Spotlight è aperto per configurare **Generali**, **Ricerca**, **Aspetto** e **AI**.

## Funzionalità

| Cosa digitare | Cosa succede |
| --- | --- |
| `saf` o `vsc` | Trova applicazioni, finestre aperte e risultati locali con apprendimento delle preferenze |
| `f fattura` o `~/Downloads` | Cerca file tramite l'indice Spotlight (`mdfind`) o naviga percorsi diretti |
| `cb ssh` o `appunti ssh` | Cerca nella cronologia appunti locale (fino a 200 elementi testo/immagine; esclude i gestori password) |
| `modalità scura`, `wifi`, `muto`, `sveglio` | Mostra interruttori live macOS e li attiva/disattiva sul posto |
| `12*7+3`, `10 chilometri in miglia` o `100 dollari in euro` | Calcola o converte unità (8 famiglie) e valute (tassi live Frankfurter) |
| `ricordami tra 20m di controllare il forno` | Crea un promemoria nativo su macOS (EventKit / Promemoria) |
| `riunione con sarah domani alle 13:00 per 2 ore` | Crea un evento nativo in Calendario Apple |
| `ports:`, `ssh:`, `docker:`, `services:`, `mounts:`, `audio:`, `wifi:`, `bluetooth:` | Esplora viste di sistema macOS live (cambia audio CoreAudio, connetti Bluetooth, segui log Docker/`launchctl`, SSH nel Terminale) |
| `gh swift` o `tr ciao in inglese` | Cerca su GitHub, YouTube, Wikipedia, Homebrew, Apple Developer, DeepL e altri |
| `man tar` o `tldr git` | Consulta manuali e cheat-sheet rapidi dei comandi |
| Un link di invito Spotify Jam | Apre direttamente l'app desktop di Spotify |
| `ai: spiega come funziona il DNS` | Chiedi all'AI tramite Claude CLI o Codex CLI con 12 tipi di schede visive validate |

## Scorciatoie da tastiera

- **↑ / ↓** — Sposta la selezione
- **Invio** — Esegue l'azione principale (le azioni distruttive richiedono una seconda pressione)
- **⇧ + Invio** — Esegue l'azione secondaria (Mostra nel Finder, Copia URL/comando, Chiudi finestra, ecc.)
- **→** su una cartella — Entra nella navigazione cartelle nel pannello anteprima a destra
- **←** durante la navigazione — Risale di un livello o torna ai risultati
- **Tab** — Autocompleta prefissi vista, nomi di app o percorsi cartelle
- **⌘ ,** — Apre le Impostazioni di Spotlight
- **Esc** — Esce dalla cartella → pulisce la ricerca → nasconde Spotlight

## Chiedi all'AI e schede visive

Attiva **Chiedi all'AI** in **Impostazioni → AI** e seleziona **Claude CLI** o **Codex CLI** installato e autenticato. Invia domande con `ai:` + Invio. Tutte le 12 schede visive sono validate localmente e renderizzate nativamente in SwiftUI:

`map`, `weather`, `palette`, `chart` (linea/barre/ciambella), `comparison`, `timeline`, `diagram`, `checklist`, `dashboard` (metriche locali macOS CPU/memoria/disco/`launchctl`), `places`, `diff` e `gallery` (con azioni esplicite Salva in `~/Pictures/Spotlight` e Imposta sfondo macOS).

## Permessi macOS opzionali

- **Accessibilità** (*Impostazioni di Sistema → Privacy e sicurezza → Accessibilità*): migliora il cambio finestra per portare in primo piano o chiudere una finestra specifica. Le scorciatoie globali (`RegisterEventHotKey`) funzionano senza Accessibilità.
- **Promemoria e Calendari**: richiesti solo quando crei un promemoria o un evento.
- **Bluetooth / Posizione (Wi-Fi)**: usati solo quando apri le viste `bluetooth:` o `wifi:`.

## Licenza

MIT — vedi [LICENSE](LICENSE). Non affiliato ad Apple o Raycast.
