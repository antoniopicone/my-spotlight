pragma Singleton
import QtQuick
import Quickshell
import "../lib/Strings.js" as Strings

// The interface language, from the session locale. SPOTLIGHT_LANG overrides
// it; offscreen test runs stay in English.
QtObject {
  readonly property string language: Quickshell.env("QT_QPA_PLATFORM") === "offscreen"
    ? Strings.language([Quickshell.env("SPOTLIGHT_LANG")])
    : Strings.language([Quickshell.env("SPOTLIGHT_LANG"), Quickshell.env("LANGUAGE"),
        Quickshell.env("LC_ALL"), Quickshell.env("LC_MESSAGES"), Quickshell.env("LANG")])

  function t(text, first, second) {
    if (first === undefined) return Strings.translate(language, text)
    if (second === undefined) return Strings.translate(language, text, first)
    return Strings.translate(language, text, first, second)
  }

  function command(entry) { return Strings.command(language, entry) }
  function rowTitle(row) { return Strings.rowTitle(language, row) }
  function rowSubtitle(row) { return Strings.rowSubtitle(language, row) }
  function preview(built) { return Strings.preview(language, built) }
}
