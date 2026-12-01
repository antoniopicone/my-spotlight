pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Spotlight's palette: whatever the active desktop theme says. bin/spotlight-theme
// resolves it (macish / Omarchy theme, Hyprland decoration, fonts); the values
// here are only what paints until it answers, or when it cannot.
QtObject {
  id: colorRoot

  // The whole resolved theme. Style reads geometry and fonts from it.
  property var theme: ({})

  function token(name, fallback) {
    var value = colorRoot.theme[name]
    return value === undefined || value === null ? fallback : value
  }

  function mix(first, second, amount) {
    return Qt.rgba(first.r + (second.r - first.r) * amount,
                   first.g + (second.g - first.g) * amount,
                   first.b + (second.b - first.b) * amount, 1)
  }

  function fade(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, color.a * alpha)
  }

  readonly property bool dark: token("dark", true)

  readonly property color background: token("background", "#1e1e22")
  readonly property color foreground: token("foreground", "#f5f5f7")
  readonly property color muted: token("muted", "#a1a1a6")
  // Between the two: supporting copy inside a card.
  readonly property color secondary: mix(foreground, muted, 0.45)
  readonly property color accent: token("accent", "#0a84ff")
  readonly property color onAccent: token("onAccent", "#ffffff")
  readonly property color urgent: token("urgent", "#ff453a")
  readonly property color card: token("card", "#2c2c2e")
  readonly property color cardHover: token("cardHover", "#3a3a3c")
  readonly property color stroke: token("stroke", "#24f5f5f7")
  readonly property color border: token("border", "#24f5f5f7")
  readonly property color selected: token("selected", "#380a84ff")

  // The theme's named hues, for content that has to tell things apart.
  readonly property color blue: token("blue", "#6fa0d8")
  readonly property color magenta: token("magenta", "#b58bd0")
  readonly property color cyan: token("cyan", "#5fb3b3")
  readonly property color green: token("green", "#7fb069")
  readonly property color yellow: token("yellow", "#e8b84a")
  readonly property color orange: token("orange", "#d98a4e")

  readonly property real backgroundAlpha: token("backgroundAlpha", 0.92)

  readonly property QtObject menu: QtObject {
    readonly property color background: colorRoot.background
    readonly property color text: colorRoot.foreground
    readonly property color selectedText: colorRoot.token("selectedText", "#f5f5f7")
    readonly property color scrim: colorRoot.fade(
      colorRoot.token("scrim", "#000000"), colorRoot.token("scrimAlpha", 0.2))
  }

  readonly property QtObject popups: QtObject {
    readonly property color background: colorRoot.card
  }

  function refresh() {
    if (Quickshell.env("QT_QPA_PLATFORM") === "offscreen") return
    if (themeProbe.running) _again.restart()
    else themeProbe.running = true
  }

  function apply(raw) {
    try {
      var parsed = JSON.parse(raw)
      if (parsed && typeof parsed === "object") colorRoot.theme = parsed
    } catch (error) {
      console.warn("Spotlight: unreadable theme:", error)
    }
  }

  property Process _probe: Process {
    id: themeProbe
    command: [Qt.resolvedUrl("../bin/spotlight-theme").toString().replace(/^file:\/\//, "")]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: colorRoot.apply(text)
    }
  }

  // A switch rewrites several sources in turn: wait for them to settle, and
  // read once more if one changed while a read was running.
  property Timer _settle: Timer {
    id: _again
    interval: 400
    onTriggered: colorRoot.refresh()
  }

  // Light / dark switches arrive as they happen; everything else is read again
  // each time Spotlight opens.
  property Process _monitor: Process {
    command: ["gsettings", "monitor", "org.gnome.desktop.interface", "color-scheme"]
    running: Quickshell.env("QT_QPA_PLATFORM") !== "offscreen"
    stdout: SplitParser { onRead: _again.restart() }
  }

  property FileView _themeName: FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
      + "/macish/current/theme.name"
    watchChanges: true
    printErrors: false
    onFileChanged: { reload(); _again.restart() }
  }

  Component.onCompleted: refresh()
}
