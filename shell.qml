import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Standalone Quickshell entry point for Spotlight on Ubuntu 26.10 + Hyprland.
//
// Run daemon:
//   quickshell -p /path/to/my-spotlight -n -d
//   (or after install: qs -c spotlight -n -d)
//
// Toggle from Hyprland keybind:
//   spotlight-ctl toggle
//   (or directly: qs ipc -c spotlight call spotlight toggle)
ShellRoot {
  id: shellRoot

  // Minimal host facade matching what Spotlight.qml expects from a shell host.
  QtObject {
    id: hostShell
    property var appLibrary: null
    function hide(_pluginId) {}
  }

  Spotlight {
    id: spotlight
    shell: hostShell
    manifest: ({
      id: "spotlight",
      name: "Spotlight",
      version: "1.7.12-ubuntu-macish"
    })
  }

  IpcHandler {
    target: "spotlight"

    function toggle(): void {
      Commons.Color.refresh()
      spotlight.toggle()
    }

    function open(payloadJson: string): void {
      Commons.Color.refresh()
      spotlight.open(payloadJson || "{}")
    }

    function close(): void {
      spotlight.dismiss()
    }

    function query(initialQuery: string): void {
      Commons.Color.refresh()
      spotlight.open(JSON.stringify({ query: String(initialQuery || "") }))
    }

    function reloadTheme(): void {
      Commons.Color.refresh()
    }
  }
}
