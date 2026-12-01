import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../components"

ArtifactCard {
  id: diffCard
  glyph: "󰕚"
  subtitle: artifact.note
  ArtifactText {
    Layout.fillWidth: true
    text: I18n.t("PREVIEW ONLY · NO FILES CHANGED")
    color: diffCard.mutedText
    font.pixelSize: Style.font.caption
    font.weight: Font.DemiBold
  }
  Repeater {
    model: diffCard.artifact.files
    delegate: ColumnLayout {
      id: file
      required property var modelData
      Layout.fillWidth: true
      spacing: 12
      RowLayout {
        Layout.fillWidth: true
        ArtifactText {
          Layout.fillWidth: true
          text: file.modelData.path
          font.family: Style.font.family
          font.weight: Font.DemiBold
        }
        ArtifactText { text: "+" + file.modelData.added; color: Color.green; font.weight: Font.DemiBold }
        ArtifactText { text: "−" + file.modelData.removed; color: Color.urgent; font.weight: Font.DemiBold }
      }
      Rectangle {
        Layout.fillWidth: true
        implicitHeight: lines.implicitHeight + 16
        radius: 12
        color: Color.background
        border.color: Color.stroke
        clip: true
        ColumnLayout {
          id: lines
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
          spacing: 0
          ArtifactText {
            Layout.fillWidth: true
            visible: file.modelData.rows.length === 0
            text: I18n.t("No changes")
            color: diffCard.mutedText
          }
          Repeater {
            model: file.modelData.rows
            delegate: Rectangle {
              id: line
              required property var modelData
              Layout.fillWidth: true
              implicitHeight: Math.max(code.implicitHeight, 18) + 8
              color: modelData.kind === "added" ? Color.fade(Color.green, 0.13) : modelData.kind === "removed" ? Color.fade(Color.urgent, 0.14)
                : modelData.kind === "hunk" ? Color.fade(Color.accent, 0.11) : "transparent"
              RowLayout {
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                spacing: 8
                ArtifactText {
                  Layout.preferredWidth: 30
                  text: line.modelData.old
                  color: Color.muted
                  horizontalAlignment: Text.AlignRight
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption + 1
                }
                ArtifactText {
                  Layout.preferredWidth: 30
                  text: line.modelData.new
                  color: Color.muted
                  horizontalAlignment: Text.AlignRight
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption + 1
                }
                ArtifactText {
                  Layout.preferredWidth: 12
                  text: line.modelData.kind === "added" ? "+" : line.modelData.kind === "removed" ? "−" : ""
                  color: line.modelData.kind === "added" ? Color.green : Color.urgent
                  font.family: Style.font.family
                }
                ArtifactText {
                  id: code
                  Layout.fillWidth: true
                  text: line.modelData.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                  wrapMode: Text.WrapAnywhere
                  color: line.modelData.kind === "added" ? Color.green : line.modelData.kind === "removed" ? Color.urgent
                    : line.modelData.kind === "hunk" ? Color.accent : Color.foreground
                }
              }
            }
          }
        }
      }
      RowLayout {
        spacing: 8
        Pill {
          chrome: diffCard.actionChrome
          text: I18n.t("Copy proposed config")
          Accessible.role: Accessible.Button
          Accessible.name: I18n.t("Copy proposed configuration for ") + file.modelData.path
          onClicked: diffCard.copyRequested(file.modelData.after)
        }
        Pill {
          chrome: diffCard.actionChrome
          text: I18n.t("Copy diff")
          enabled: file.modelData.diff !== ""
          opacity: enabled ? 1 : .4
          Accessible.role: Accessible.Button
          Accessible.name: I18n.t("Copy diff for ") + file.modelData.path
          onClicked: diffCard.copyRequested(file.modelData.diff)
        }
      }
    }
  }
}
