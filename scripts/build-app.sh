#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Spotlight"
BUNDLE_ID="io.github.maajix.spotlight.macos"
BUILD_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "Building $APP_NAME (release)..."
cd "$ROOT_DIR"
# shellcheck disable=SC2086
swift build -c release ${SWIFT_FLAGS:-}

# shellcheck disable=SC2086
BIN_DIR="$(swift build -c release ${SWIFT_FLAGS:-} --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP_NAME"
BUNDLE_RES="$BIN_DIR/Spotlight_SpotlightCore.bundle"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

if [ -d "$BUNDLE_RES" ]; then
  cp -R "$BUNDLE_RES" "$RESOURCES_DIR/"
fi

# Generate a simple app icon if sips/iconutil are available or fall back cleanly
cat > "$CONTENTS/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>it</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.7.12</string>
    <key>CFBundleVersion</key>
    <string>1712</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSRemindersUsageDescription</key>
    <string>Spotlight crea promemoria quando digiti richieste in linguaggio naturale.</string>
    <key>NSCalendarsUsageDescription</key>
    <string>Spotlight crea eventi di calendario quando digiti appuntamenti in linguaggio naturale.</string>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>Spotlight elenca e connette i dispositivi Bluetooth abbinati nella vista bluetooth:.</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS Accessibility & permissions bind cleanly
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
fi

echo "Built: $APP_BUNDLE"
if [ "${1:-}" = "--install" ]; then
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP_BUNDLE" "/Applications/$APP_NAME.app"
  echo "Installed to /Applications/$APP_NAME.app"
fi
