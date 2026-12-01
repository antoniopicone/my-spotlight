"""Drag the card with real Qt mouse events, using Spotlight.qml's own code."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / "Spotlight.qml").read_text()


def between(start, end):
    return source[source.index(start):source.index(end, source.index(start))]


dragging = between("  property var dragPosition: null", "  // ------------------------------------------------------------- lifecycle")
travel = between("      readonly property real travelX", "\n      radius: root.cardRadius")

with tempfile.TemporaryDirectory(prefix="spotlight-drag-") as directory:
    directory = Path(directory)
    (directory / "Commons").symlink_to(ROOT / "Commons")
    (directory / "lib").symlink_to(ROOT / "lib")
    (directory / "shell.qml").write_text('''import Quickshell
import QtQuick
import QtQuick.Window
import QtTest
import qs.Commons
ShellRoot {
  Window {
    id: win
    width: 1600; height: 1000; visible: true
    Item {
      id: root
      anchors.fill: parent
      property var settings: ({ verticalPosition: 50, horizontalPosition: 50 })
      property var saved: []
      property int maxCardHeight: 560
      function queueSettings(patch) { saved = saved.concat([patch]) }
''' + dragging + '''
      Item {
        id: panel
        anchors.fill: parent
        Rectangle {
          id: card
          width: 960; height: 560
''' + travel + '''
          CardDrag { anchors.fill: parent; surface: card }
        }
      }
    }
    TestEvent { id: events }
    Timer {
      interval: 300; running: true
      onTriggered: {
        function check(ok, text) { if (!ok) throw new Error(text + " " + card.x + "," + card.y + " " + JSON.stringify(root.saved)) }
        function drag(dx, dy) {
          var from = card.mapToItem(null, 100, 520)
          events.mousePress(root, from.x, from.y, Qt.LeftButton, Qt.NoModifier, -1)
          for (var step = 1; step <= 4; step++)
            events.mouseMove(root, from.x + dx * step / 4, from.y + dy * step / 4, -1, Qt.LeftButton, Qt.NoModifier)
          events.mouseRelease(root, from.x + dx, from.y + dy, Qt.LeftButton, Qt.NoModifier, -1)
        }
        try {
          var x = card.x, y = card.y
          drag(120, -80)
          check(Math.abs(card.x - x - 120) <= 4 && Math.abs(card.y - y + 80) <= 4, "Card did not follow the pointer")
          check(root.saved.length === 1 && root.saved[0].horizontalPosition > 50
                && root.saved[0].verticalPosition < 50, "Position was not saved")
          drag(5000, 5000)
          check(root.settings.horizontalPosition === 100 && root.settings.verticalPosition === 100, "Card left the screen")
          var count = root.saved.length
          drag(1, 1)
          check(root.saved.length === count, "A click moved the card")
          console.log("DRAG_SMOKE_OK")
        } catch (error) { console.error(error) }
        Qt.quit()
      }
    }
  }
}
''')
    (directory / "runtime").mkdir(mode=0o700)
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QPA_PLATFORMTHEME="",
               QT_STYLE_OVERRIDE="Fusion", XDG_RUNTIME_DIR=str(directory / "runtime"))
    result = subprocess.run(["quickshell", "-p", str(directory / "shell.qml")],
                            env=env, capture_output=True, text=True, timeout=10)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "DRAG_SMOKE_OK" in output, output
    print("The card follows a drag, stays on screen, saves its position and ignores plain clicks")
