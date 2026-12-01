import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../components"

Rectangle {
  id: weather
  required property var artifact
  required property SpotlightPalette chrome
  signal openRequested(string url)

  readonly property var days: artifact.days || []
  readonly property var primaryDay: days.length ? days[0] : ({})
  readonly property bool isRain: artifact.variant === "rain"
  readonly property bool unavailable: artifact.variant === "unavailable"

  function hasNumber(value) { return typeof value === "number" && isFinite(value) }
  function temperature(value) { return hasNumber(value) ? Math.round(value) + "°" : "—" }
  function iconFor(summary) {
    var text = String(summary || "").toLowerCase()
    if (/gewitter|thunder|storm/.test(text)) return "⚡"
    if (/schnee|snow/.test(text)) return "❄"
    if (/regen|rain|schauer|drizzle/.test(text)) return "☂"
    if (/sonn|sun|klar|clear/.test(text)) return "☀"
    return "☁"
  }

  implicitHeight: content.implicitHeight + 40
  radius: Style.radius.card
  clip: true
  border.width: 1
  border.color: Color.stroke
  color: Color.card

  ColumnLayout {
    id: content
    anchors { left: parent.left; right: parent.right; top: parent.top }
    anchors.margins: 20
    spacing: 16

    RowLayout {
      Layout.fillWidth: true
      spacing: 12

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Text {
          Layout.fillWidth: true
          text: weather.artifact.location
          textFormat: Text.PlainText
          color: Color.foreground
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title + 3
          font.bold: true
          elide: Text.ElideRight
        }
        Text {
          text: weather.unavailable ? I18n.t("Forecast unavailable")
            : Qt.formatDate(new Date(weather.primaryDay.date + "T12:00:00"), "dddd, d. MMMM")
          color: Color.secondary
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
        }
      }

      Text {
        text: weather.iconFor(weather.primaryDay.summary)
        color: Color.foreground
        font.family: Style.font.menuFamily
        font.pixelSize: 44
      }
    }

    RowLayout {
      Layout.fillWidth: true
      visible: !weather.unavailable
      spacing: 20

      Text {
        text: weather.unavailable ? "" : weather.isRain ? Math.round(weather.primaryDay.rainPercent) + "%"
          : weather.temperature(weather.artifact.variant === "current" ? weather.primaryDay.temperatureC
            : weather.hasNumber(weather.primaryDay.highC) ? weather.primaryDay.highC : weather.primaryDay.lowC)
        color: Color.foreground
        font.family: Style.font.menuFamily
        font.pixelSize: 58
        font.weight: Font.Light
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Text {
          Layout.fillWidth: true
          text: weather.primaryDay.summary || ""
          textFormat: Text.PlainText
          color: Color.foreground
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.subtitle + 1
          font.bold: true
          wrapMode: Text.WordWrap
        }
        Text {
          visible: weather.isRain || weather.hasNumber(weather.primaryDay.highC)
            || weather.hasNumber(weather.primaryDay.lowC)
          text: weather.isRain ? I18n.t("Rain probability")
            : "H: " + weather.temperature(weather.primaryDay.highC) + "   L: "
              + weather.temperature(weather.primaryDay.lowC)
          color: Color.secondary
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
        }
      }
    }

    Rectangle {
      Layout.fillWidth: true
      visible: !weather.unavailable
      implicitHeight: forecastColumn.implicitHeight + 24
      radius: 12
      color: Color.fade(Color.foreground, 0.04)
      border.width: 1
      border.color: Color.stroke

      ColumnLayout {
        id: forecastColumn
        anchors { left: parent.left; right: parent.right; top: parent.top }
        anchors.margins: 12
        spacing: 10

        Text {
          text: weather.isRain ? "RAIN OUTLOOK" : I18n.t("FORECAST · ") + weather.days.length + (weather.days.length === 1 ? " DAY" : " DAYS")
          color: Color.secondary
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
          font.bold: true
          font.letterSpacing: 1.2
        }

        Repeater {
          model: weather.days
          delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 10

            Text {
              Layout.preferredWidth: 95
              text: new Date(modelData.date + "T12:00:00").toLocaleDateString(
                Qt.locale(I18n.language === "it" ? "it_IT" : "en_US"), "ddd d MMM")
              color: Color.foreground
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              font.bold: true
            }
            Text {
              text: weather.iconFor(modelData.summary)
              color: Color.foreground
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body + 3
            }
            Text {
              Layout.fillWidth: true
              text: modelData.summary
              textFormat: Text.PlainText
              color: Color.secondary
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }
            Text {
              visible: weather.hasNumber(modelData.lowC) || weather.hasNumber(modelData.highC)
              text: weather.temperature(modelData.lowC) + "  /  " + weather.temperature(modelData.highC)
              color: Color.foreground
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
            }
            Rectangle {
              visible: weather.hasNumber(modelData.rainPercent)
              Layout.preferredWidth: 56
              implicitHeight: 4
              radius: 2
              color: Color.muted
              Rectangle {
                width: parent.width * modelData.rainPercent / 100
                height: parent.height
                radius: 2
                color: Color.accent
              }
            }
            Text {
              visible: weather.hasNumber(modelData.rainPercent)
              Layout.preferredWidth: 48
              horizontalAlignment: Text.AlignRight
              text: Math.round(modelData.rainPercent) + "%"
              color: Color.accent
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }

    Text {
      Layout.fillWidth: true
      visible: weather.unavailable
      text: weather.artifact.message || ""
      textFormat: Text.PlainText
      color: Color.secondary
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.body + 1
      wrapMode: Text.WordWrap
    }

    RowLayout {
      Layout.fillWidth: true
      visible: !weather.unavailable
      spacing: 8
      Text {
        Layout.fillWidth: true
        text: I18n.t("Checked %1 UTC", weather.artifact.retrievedAt.slice(11, 16))
        color: Color.muted
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
      }
      TextButton {
        chrome: weather.chrome
        text: weather.artifact.sourceUrl.split("/")[2] + " ↗"
        color: Color.foreground
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
        onClicked: weather.openRequested(weather.artifact.sourceUrl)
      }
    }
  }
}
