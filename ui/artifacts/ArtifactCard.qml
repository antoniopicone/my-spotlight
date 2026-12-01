import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../components"

Rectangle {
  id: card
  required property var artifact
  default property alias contents: body.data
  property string subtitle: ""
  property string sourceUrl: ""
  property string retrievedAt: ""
  property string glyph: ""
  readonly property color secondaryText: Color.secondary
  readonly property color mutedText: Color.muted
  readonly property SpotlightPalette actionChrome: SpotlightPalette {
    foreground: Color.foreground
    accent: Color.accent
    fontFamily: Style.font.menuFamily
    rowRadius: 16
  }
  signal openRequested(string url)
  signal copyRequested(string value)

  implicitHeight: layout.implicitHeight + 40
  radius: Style.radius.card
  clip: true
  color: Color.card
  border.color: Color.stroke
  border.width: 1

  data: [ColumnLayout {
    id: layout
    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
    spacing: 20

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 5
      RowLayout {
        Layout.fillWidth: true
        spacing: 10
        IconTile {
          visible: card.glyph !== ""
          chrome: card.actionChrome
          glyph: card.glyph
          size: 32
          radius: 10
          color: Color.fade(Color.foreground, 0.08)
        }
        ArtifactText {
          Layout.fillWidth: true
          text: card.artifact.title || ""
          font.pixelSize: Style.font.title + 3
          font.weight: Font.DemiBold
        }
      }
      ArtifactText {
        Layout.fillWidth: true
        visible: card.subtitle !== ""
        text: card.subtitle
        color: card.secondaryText
        font.pixelSize: Style.font.body
      }
    }

    ColumnLayout {
      id: body
      Layout.fillWidth: true
      spacing: 16
    }

    RowLayout {
      Layout.fillWidth: true
      visible: card.sourceUrl !== "" || card.retrievedAt !== ""
      ArtifactText {
        Layout.fillWidth: true
        text: card.retrievedAt ? I18n.t("Checked ") + card.retrievedAt.slice(0, 16).replace("T", " ") + " UTC" : ""
        font.pixelSize: Style.font.caption
        color: card.mutedText
      }
      TextButton {
        visible: card.sourceUrl !== ""
        chrome: card.actionChrome
        text: card.sourceUrl.split("/")[2] + " ↗"
        color: Color.accent
        font.family: Style.font.menuFamily
        onClicked: card.openRequested(card.sourceUrl)
      }
    }
  }]
}
