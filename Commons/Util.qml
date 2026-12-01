pragma Singleton
import QtQuick
import Quickshell

QtObject {
  function alpha(color, opacity) {
    var c = Qt.color(color)
    return Qt.rgba(c.r, c.g, c.b, clamp(Number(opacity), 0, 1))
  }

  function clamp(value, low, high) {
    var n = Number(value)
    if (isNaN(n)) return low
    return Math.max(low, Math.min(high, n))
  }

  function execArgv(argv) {
    if (!Array.isArray(argv) || argv.length === 0) return
    var clean = []
    for (var i = 0; i < argv.length; i++) clean.push(String(argv[i]))
    Quickshell.execDetached(clean)
  }

  function fileUrl(path) {
    var s = String(path || "")
    if (!s) return ""
    if (s.indexOf("file://") === 0) return s
    var parts = s.split("/")
    for (var i = 0; i < parts.length; i++) parts[i] = encodeURIComponent(parts[i])
    return "file://" + parts.join("/")
  }
}
