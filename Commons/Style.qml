pragma Singleton
import QtQuick
import qs.Commons

// Typography, geometry and shadow of the active theme (see Color.theme), plus
// Spotlight's own type scale.
QtObject {
  id: styleRoot

  property real scale: 1.0

  readonly property QtObject font: QtObject {
    // Monospace: code, formulas and glyphs. Nerd Font icons fall back through
    // fontconfig when the theme's face has none.
    readonly property string family: Color.token("monoFamily", "JetBrainsMono Nerd Font")
    readonly property string menuFamily: Color.token("fontFamily", "Adwaita Sans")
    readonly property int baseSize: Math.round(13 * styleRoot.scale)
    readonly property int caption: Math.round(11 * styleRoot.scale)
    readonly property int subtitle: Math.round(12 * styleRoot.scale)
    readonly property int body: Math.round(13 * styleRoot.scale)
    readonly property int title: Math.round(14 * styleRoot.scale)
    readonly property int display: Math.round(20 * styleRoot.scale)
    readonly property int displayLarge: Math.round(28 * styleRoot.scale)
    readonly property int iconLarge: Math.round(28 * styleRoot.scale)
  }

  // Section headings and footer hints. Segnale sets them in spaced
  // monospace capitals.
  readonly property QtObject label: QtObject {
    readonly property bool uppercase: Color.token("labelUppercase", false)
    readonly property string family: uppercase ? styleRoot.font.family : styleRoot.font.menuFamily
    readonly property int capitalization: uppercase ? Font.AllUppercase : Font.MixedCase
    readonly property real spacing: Color.token("labelSpacing", 0)
  }

  readonly property QtObject radius: QtObject {
    readonly property int panel: styleRoot.space(Color.token("radius", 16))
    readonly property int row: styleRoot.space(Color.token("rowRadius", 8))
    readonly property int card: styleRoot.space(Color.token("cardRadius", 14))
  }

  readonly property int borderWidth: Color.token("borderWidth", 1)

  // { color, blur, x, y, hard } or null for none.
  readonly property var shadow: Color.token("shadow", null)

  // The theme's own accents on the launcher: tinted search glyph and a dot on
  // the selected row.
  readonly property bool signature: Color.token("signature", false)

  readonly property QtObject spacing: QtObject {
    readonly property int hairline: 1
  }

  function space(n) {
    return Math.round(Number(n) * styleRoot.scale)
  }
}
