import QtQuick
import QtQuick.Effects
import qs.Commons

// The active theme's shadow under one surface: a flat offset sheet or a soft
// halo. Declare it before the surface, as its sibling.
Item {
  id: shadow

  required property Item target
  property real radius: 0

  readonly property var spec: Style.shadow

  visible: shadow.spec !== null && shadow.target.visible
  x: shadow.target.x
  y: shadow.target.y
  width: shadow.target.width
  height: shadow.target.height
  opacity: shadow.target.opacity
  scale: shadow.target.scale
  transformOrigin: shadow.target.transformOrigin

  Rectangle {
    visible: shadow.spec !== null && shadow.spec.hard
    x: shadow.spec ? shadow.spec.x : 0
    y: shadow.spec ? shadow.spec.y : 0
    width: parent.width
    height: parent.height
    radius: shadow.radius
    color: shadow.spec ? shadow.spec.color : "transparent"
  }

  RectangularShadow {
    visible: shadow.spec !== null && !shadow.spec.hard
    anchors.fill: parent
    radius: shadow.radius
    blur: shadow.spec ? shadow.spec.blur : 0
    offset: Qt.vector2d(shadow.spec ? shadow.spec.x : 0, shadow.spec ? shadow.spec.y : 0)
    color: shadow.spec ? shadow.spec.color : "transparent"
  }
}
