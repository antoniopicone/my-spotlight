#!/usr/bin/env bash
# Installer for Spotlight (Ubuntu 26.10 + Hyprland + Macish theme).
set -euo pipefail

ROOT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
HYPR_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
BIN_DIR="$HOME/.local/bin"
SYSTEMD_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

chmod +x "$ROOT_DIR/bin/spotlight-ctl" \
         "$ROOT_DIR/bin/spotlight-helper" \
         "$ROOT_DIR/bin/spotlight-hold.bash" \
         "$ROOT_DIR/bin/spotlight-prefill.bash"

mkdir -p "$QS_DIR" "$BIN_DIR" "$HYPR_DIR" "$SYSTEMD_DIR" \
         "${XDG_CONFIG_HOME:-$HOME/.config}/spotlight" \
         "${XDG_STATE_HOME:-$HOME/.local/state}/spotlight"

ln -sfn "$ROOT_DIR" "$QS_DIR/spotlight"
ln -sfn "$ROOT_DIR/bin/spotlight-ctl" "$BIN_DIR/spotlight-ctl"
cp "$ROOT_DIR/config/hyprland-spotlight.conf" "$HYPR_DIR/spotlight.conf"
cp "$ROOT_DIR/config/spotlight.service" "$SYSTEMD_DIR/spotlight.service"

HYPR_CONF="$HYPR_DIR/hyprland.conf"
SOURCE_LINE="source = ~/.config/hypr/spotlight.conf"
if [ -f "$HYPR_CONF" ]; then
  if ! grep -Fq "$SOURCE_LINE" "$HYPR_CONF"; then
    printf '\n# Spotlight (Macish launcher)\n%s\n' "$SOURCE_LINE" >> "$HYPR_CONF"
    echo "Added '$SOURCE_LINE' to $HYPR_CONF"
  else
    echo "Hyprland already sources $HYPR_DIR/spotlight.conf"
  fi
else
  echo "Note: $HYPR_CONF not found. Add '$SOURCE_LINE' to your Hyprland config."
fi

if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload 2>/dev/null || true
  systemctl --user enable --now spotlight.service 2>/dev/null || true
fi

if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  hyprctl reload >/dev/null 2>&1 || true
fi

echo ""
echo "Spotlight installed for Ubuntu 26.10 + Hyprland (Macish theme)!"
echo "  Quickshell config: $QS_DIR/spotlight"
echo "  CLI control:       $BIN_DIR/spotlight-ctl"
echo "  Hyprland rules:    $HYPR_DIR/spotlight.conf"
echo "  Toggle shortcut:   Alt+Space (or run: spotlight-ctl toggle)"
echo "  Switch dark/light: spotlight-ctl theme toggle"
