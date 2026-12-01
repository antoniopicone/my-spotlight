# Spotlight (Ubuntu 26.10 · Hyprland · Macish)

**A fast, local-first macOS-styled command palette for Ubuntu 26.10 with Hyprland and Quickshell.**

Ported from [omarchy-spotlight](https://github.com/maajix/omarchy-spotlight) to run standalone on **Ubuntu 26.10 + Hyprland 0.56** styled by the **active desktop theme**: colors, opacity, fonts, rounding, border and shadow, in dark and light.

![Spotlight showing mixed local search results](preview.png)

## Requirements

Core packages on Ubuntu 26.10 (Hyprland session):

```bash
sudo apt install quickshell hyprland fd-find wl-clipboard cliphist libnotify-bin \
  grim slurp hyprpicker hyprsunset hyprlock hypridle waybar wf-recorder tesseract-ocr \
  wireplumber pulseaudio-utils network-manager bluez fonts-jetbrains-mono
```

> Nerd Font icons require a Nerd Font installed (e.g. `JetBrainsMono Nerd Font` or `Hack Nerd Font`).

## Install

```bash
./install.sh
```

`install.sh` sets up everything automatically:

1. Links this directory to `~/.config/quickshell/spotlight`.
2. Links `bin/spotlight-ctl` to `~/.local/bin/spotlight-ctl`.
3. Installs the Hyprland 0.56 frosted-glass layer rules & keybind to `~/.config/hypr/spotlight.conf` and adds `source = ~/.config/hypr/spotlight.conf` to `~/.config/hypr/hyprland.conf`.
4. Installs and enables the user systemd service `~/.config/systemd/user/spotlight.service`.

Make sure `~/.local/bin` is in your `PATH`, then press **Alt+Space** (or change it in the Setup Tour / `~/.config/hypr/spotlight.conf` to `SUPER, SPACE` for classic macOS Cmd+Space).

### Manual launch / testing

```bash
# Start the background daemon
spotlight-ctl daemon

# Toggle Spotlight
spotlight-ctl toggle

# Open prefilled with a query
spotlight-ctl toggle "remind me "

# Switch the desktop between dark and light (`auto` drops a manual pin)
spotlight-ctl theme toggle
spotlight-ctl theme dark
spotlight-ctl theme light
spotlight-ctl theme auto
```

## What changed in this Ubuntu 26.10 + Hyprland + Macish port

- **Standalone Quickshell runtime (`shell.qml`, `Commons/`, `Ui/`)**: No `omarchy-shell` required. Exposes a native Quickshell `IpcHandler` (`qs ipc -c spotlight call spotlight toggle|open|close|query|reloadTheme`).
- **Follows the active theme**: see [Theme](#theme).
- **Native Ubuntu 26.10 & Hyprland integrations (`bin/spotlight-ctl`, `bin/spotlight-helper`, `lib/Commands.js`, `lib/Views.js`)**:
  - **Files**: Automatically uses Ubuntu's `fdfind` (or `fd` if present).
  - **Clipboard**: Native `cliphist` history (`cliphist list` / `cliphist decode`) + `wl-copy`.
  - **Keybindings**: Manages standard `~/.config/hypr/hyprland.conf` (`bindd` / `unbind`) instead of Omarchy's `bindings.lua`.
  - **Toggles & live probes**: Night Light (`hyprsunset`), Status Bar (`waybar`), Stay Awake (`hypridle`), Window Gaps / Transparency / Fullscreen / Layout (`hyprctl`), Speaker & Mic (`wpctl`), Wi-Fi (`nmcli`), Bluetooth (`rfkill` / `bluetoothctl`), Do Not Disturb (`swaync`/`mako`/`dunst`), Dark Mode (`spotlight-ctl theme`).
  - **Screenshots, OCR, Color Picker & Recording**: `grim` + `slurp`, `tesseract`, `hyprpicker`, `wf-recorder`.
  - **Reminders**: Local scheduling via `systemd-run --user` + `notify-send` stored in `~/.local/state/spotlight/reminders.json`.
  - **XDG paths & Ubuntu UPG permissions**: Config in `~/.config/spotlight/spotlight.json`, state in `~/.local/state/spotlight/`, cache in `~/.cache/spotlight/`, with User Private Group (`umask 0002`) support.

## Theme

`bin/spotlight-theme` prints the resolved style as JSON. Later sources win:

1. A neutral built-in dark / light fallback.
2. GNOME interface fonts (`font-name`, `monospace-font-name`).
3. Hyprland `decoration:rounding`, `general:border_size`, the active border color and the shadow (`hyprctl getoption`).
4. The active macish (`~/.local/state/macish/current/theme`) or Omarchy (`~/.config/omarchy/current/theme`) theme: `colors.toml`, plus background opacity, scrim, selection and font from `shell.toml`.
5. For the **Segnale** themes, `~/.config/quickshell/macish/Theme.qml`: the palette, fonts, radii and shadow the macish shell itself uses.

Dark / light follows `color-scheme` for Segnale; other themes use their own `mode`. To pin Spotlight only, write `dark` or `light` to `~/.config/spotlight/theme`. The theme is read again each time Spotlight opens, and as soon as the color scheme or macish theme changes.

Background blur is the compositor's job: it needs `decoration:blur` enabled, a translucent theme and a blur layer rule for the `spotlight` namespace.

## Language and position

The interface follows the session locale: Italian for `it_*`, English otherwise; `SPOTLIGHT_LANG=en` or `it` overrides it. Commands are found by both their Italian and English names. Typed phrases such as `remind me in 20m` and filters such as `cb:` stay in English. Italian text lives in `lib/Strings.js`.

Drag any empty part of the window (or the search field while it is empty) to move it. The position is saved with the **Horizontal / Vertical position** settings; double-click to restore the default.

## Try it

| Type | What happens |
| --- | --- |
| `firefox` | Find apps, windows and matching local results |
| `f invoice` or `cb ssh` | Search files (`fdfind`) or clipboard history (`cliphist`) |
| `dark mode` or `night light` | Show a live toggle and switch it in place |
| `12*7+3` or `100 USD to EUR` | Calculate or convert currencies |
| `remind me in 20m to check the oven` | Schedule a local `systemd-run` reminder |
| `ports:`, `ssh:`, `audio:`, `wifi:`, `bt:`, `docker:`, `services:` | Browse live system views |
| `ub quickshell` or `gh quickshell` | Search Ubuntu Packages or GitHub |
| `ai: explain how DNS works` | Ask Claude or Codex CLI with rich visual cards (opt-in in Settings) |

Use **↑ / ↓** to select a result, **Enter** for its main action, **Shift+Enter** for its secondary action, **→ / ←** to browse folders in the preview pane, and **Esc** to clear/close.

## Running Tests

```bash
node --test
python3 -m unittest discover -s tests -p '*_test.py'
for f in tests/qml_*_smoke.py; do python3 "$f" || exit 1; done
```

MIT, see [LICENSE](LICENSE). Spotlight is not affiliated with Apple or Raycast.
