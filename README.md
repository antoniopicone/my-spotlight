# Spotlight per macOS

> Cerchi la versione per Linux (Ubuntu + Hyprland)? Vai a [Versione Linux](#versione-linux-ubuntu--hyprland--quickshell).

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

## Versione Linux (Ubuntu · Hyprland · Quickshell)

Il ramo originale per **Ubuntu 26.10 + Hyprland** (runtime Quickshell/QML) vive nello stesso repository: `shell.qml`, `Spotlight.qml`, `Commons/`, `Ui/`, `ui/`, `lib/`, `bin/` e `install.sh`. Segue il **tema attivo del desktop**: colori, opacità, font, arrotondamento, bordo e ombra, in scuro e chiaro.

### Requisiti

```bash
sudo apt install quickshell hyprland fd-find wl-clipboard cliphist libnotify-bin \
  grim slurp hyprpicker hyprsunset hyprlock hypridle waybar wf-recorder tesseract-ocr \
  wireplumber pulseaudio-utils network-manager bluez fonts-jetbrains-mono
```

Per le icone serve una Nerd Font (per esempio `JetBrainsMono Nerd Font`).

### Installazione

```bash
./install.sh
```

Lo script:

1. collega questa cartella a `~/.config/quickshell/spotlight`;
2. collega `bin/spotlight-ctl` a `~/.local/bin/spotlight-ctl`;
3. installa le regole Hyprland e la scorciatoia in `~/.config/hypr/spotlight.conf` e aggiunge il `source` a `hyprland.conf`;
4. installa e abilita il servizio utente `spotlight.service`.

Assicurati che `~/.local/bin` sia nel `PATH`, poi premi **Alt+Spazio** (modificabile in `~/.config/hypr/spotlight.conf`, per esempio `SUPER, SPACE`).

### Uso da terminale

```bash
spotlight-ctl daemon              # avvia il demone
spotlight-ctl toggle              # apre/chiude Spotlight
spotlight-ctl toggle "remind me " # apre con una query precompilata
spotlight-ctl theme toggle        # scuro/chiaro (anche: dark, light, auto)
```

### Tema

`bin/spotlight-theme` stampa lo stile risolto come JSON. Le fonti successive sovrascrivono le precedenti:

1. un fallback neutro scuro/chiaro;
2. i font di interfaccia GNOME;
3. `decoration:rounding`, bordo e ombra di Hyprland (`hyprctl getoption`);
4. il tema attivo di macish (`~/.local/state/macish/current/theme`) o Omarchy (`~/.config/omarchy/current/theme`): `colors.toml` e `shell.toml`;
5. per i temi **Segnale**, `~/.config/quickshell/macish/Theme.qml`: palette, font, raggi e ombra della shell. Segue la variante attiva (`variant`): **segnale** (accento arancione, Geist, ombra netta, etichette maiuscole) oppure **opaque** (stile macOS, SF Pro, ombra morbida).

Scuro/chiaro segue `color-scheme` per Segnale; gli altri temi usano il proprio `mode`. Per fissare solo Spotlight scrivi `dark` o `light` in `~/.config/spotlight/theme`. Il tema viene riletto a ogni apertura e quando cambia lo schema colori o il tema macish. La sfocatura dello sfondo spetta al compositor (`decoration:blur` e una layer rule per il namespace `spotlight`).

### Lingua e posizione

L'interfaccia segue la lingua di sessione (italiano per `it_*`, inglese altrimenti); `SPOTLIGHT_LANG=en` o `it` la forza. I testi italiani sono in `lib/Strings.js`. Trascina una parte vuota della finestra per spostarla; doppio clic per ripristinare la posizione.

### Test

```bash
node --test
python3 -m unittest discover -s tests -p '*_test.py'
for f in tests/qml_*_smoke.py; do python3 "$f" || exit 1; done
```

## Licenza

MIT — vedi [LICENSE](LICENSE). Non affiliato ad Apple o Raycast.
