"""bin/spotlight-theme: which source wins, in which mode."""
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

SCRIPT = str(Path(__file__).resolve().parents[1] / "bin" / "spotlight-theme")
LOADER = SourceFileLoader("spotlight_theme", SCRIPT)
THEME = module_from_spec(spec_from_loader(LOADER.name, LOADER))
LOADER.exec_module(THEME)

COLORS = '''mode = "dark"
accent = "#7daea3"
background = "#282828"
foreground = "#d4be98"
red = "#ea6962"
'''
SHELL = '''[launcher]
background-alpha = 0.95
scrim = "#101010"
scrim-alpha = 0.5
[font]
family = "Shell Sans"
'''
QML = '''
    readonly property var night: ({
        panel: "#111111", card: "#1A1A1A", text: "#EDEDE8", signal: "#FF4A1C",
        stroke: "#2A2A2A", shadow: Qt.rgba(0, 0, 0, 0.7), hardShadow: true
    })
    readonly property var day: ({
        panel: "#FAFAFA", text: "#1D1D1F", signal: "#CB4B16",
        stroke: Qt.rgba(0.114, 0.114, 0.122, 0.16), hardShadow: false
    })
    readonly property string fontFamily: "Geist"
    readonly property string mono: "Geist Mono"
    readonly property int radiusPanel: 20
    readonly property int radiusCard: 14
'''
HYPR = {
    "decoration:rounding": {"int": 6},
    "general:border_size": {"int": 2},
    "general:col.active_border": {"gradient": "99ffffff ff000000 45deg"},
    "decoration:shadow:enabled": {"bool": False},
}


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


class ThemeTest(unittest.TestCase):
    def resolve(self, name=None, scheme="'prefer-dark'", hypr=None, extra=None):
        def run(argv):
            if argv[0] == "hyprctl":
                return json.dumps((hypr or {}).get(argv[2], {}))
            if argv[-1] == "color-scheme":
                return scheme
            return "'Desk Mono 10'" if argv[-1].startswith("monospace") else "'Desk Sans 11'"

        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            if name:
                current = home / ".local/state/macish/current"
                write(current / "theme.name", name + "\n")
                write(current / "theme/colors.toml", COLORS)
                write(current / "theme/shell.toml", SHELL)
            for path, text in (extra or {}).items():
                write(home / path, text)
            with mock.patch.object(THEME, "run", run):
                return THEME.resolve({"HOME": directory})

    def test_no_theme_keeps_the_fallback_with_hyprland_geometry(self):
        tokens = self.resolve(hypr=HYPR)
        self.assertTrue(tokens["dark"])
        self.assertEqual(tokens["fontFamily"], "Desk Sans")
        self.assertEqual(tokens["monoFamily"], "Desk Mono")
        self.assertEqual((tokens["radius"], tokens["borderWidth"]), (6, 2))
        self.assertEqual(tokens["border"], "#99ffffff")
        self.assertIsNone(tokens["shadow"])

    def test_theme_files_set_colors_opacity_and_font(self):
        tokens = self.resolve("gruvbox", scheme="'prefer-light'")
        self.assertTrue(tokens["dark"])
        self.assertEqual(tokens["background"], "#282828")
        self.assertEqual(tokens["accent"], "#7daea3")
        self.assertEqual(tokens["urgent"], "#ea6962")
        self.assertEqual(tokens["backgroundAlpha"], 0.95)
        self.assertEqual((tokens["scrim"], tokens["scrimAlpha"]), ("#101010", 0.5))
        self.assertEqual(tokens["fontFamily"], "Shell Sans")
        self.assertFalse(tokens["signature"])

    def test_segnale_takes_the_shell_palette_for_both_modes(self):
        extra = {".config/quickshell/macish/Theme.qml": QML}
        night = self.resolve("segnale-scuro", extra=extra, hypr=HYPR)
        self.assertEqual((night["background"], night["accent"]), ("#111111", "#ff4a1c"))
        self.assertEqual((night["radius"], night["rowRadius"]), (20, 12))
        self.assertEqual((night["fontFamily"], night["monoFamily"]), ("Geist", "Geist Mono"))
        self.assertEqual((night["backgroundAlpha"], night["scrimAlpha"]), (1, 0))
        self.assertEqual(night["shadow"]["color"], "#b2000000")
        self.assertTrue(night["shadow"]["hard"])
        # The day palette wins even while colors.toml still holds the dark one.
        day = self.resolve("segnale-scuro", scheme="'prefer-light'", extra=extra)
        self.assertFalse(day["dark"])
        self.assertEqual(day["background"], "#fafafa")
        self.assertEqual(day["border"], "#291d1d1f")

    def test_segnale_follows_the_opaque_variant(self):
        qml = QML.replace("readonly property var night", '''readonly property string variant: "opaque"
    readonly property var opaqueNight: ({
        panel: "#28282F", card: "#1F1F2B", text: "#D9D4C8", signal: "#5C748C",
        stroke: "#3D3D44", hardShadow: false
    })
    readonly property var night''').replace(
            'fontFamily: "Geist"', 'fontFamily: opaque ? "SF Pro Text" : "Geist"').replace(
            "radiusPanel: 20", "radiusPanel: opaque ? 17 : 20")
        tokens = self.resolve("segnale-scuro", extra={".config/quickshell/macish/Theme.qml": qml})
        self.assertEqual((tokens["background"], tokens["accent"]), ("#28282f", "#5c748c"))
        self.assertEqual((tokens["fontFamily"], tokens["radius"]), ("SF Pro Text", 17))
        self.assertFalse(tokens["signature"])
        self.assertFalse(tokens["labelUppercase"])

    def test_a_pin_overrides_the_color_scheme(self):
        tokens = self.resolve(extra={".config/spotlight/theme": "light\n"})
        self.assertFalse(tokens["dark"])

    def test_broken_sources_are_skipped(self):
        tokens = self.resolve("segnale-scuro", extra={
            ".local/state/macish/current/theme/colors.toml": "not = = toml",
            ".config/quickshell/macish/Theme.qml": "nothing here",
        })
        self.assertEqual(tokens["background"], "#1e1e22")

    def test_color_forms(self):
        self.assertEqual(THEME.parse_color("rgba(11223380)"), "#80112233")
        self.assertEqual(THEME.parse_color("rgb(112233)"), "#112233")
        self.assertEqual(THEME.parse_color("transparent"), "#00000000")
        self.assertIsNone(THEME.parse_color("hyprland.active-border"))


if __name__ == "__main__":
    unittest.main()
