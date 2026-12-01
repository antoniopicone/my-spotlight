import QtQuick

// Suppresses accidental hover selection from a stationary pointer when the
// launcher opens or rows shift under the cursor. Hover only takes effect once
// the pointer moves past a small threshold in screen-fixed coordinates.
QtObject {
  id: gate

  property Item referenceItem: null
  property real threshold: 2.0
  property bool _armed: true
  property bool _hasOrigin: false
  property real _originX: 0
  property real _originY: 0

  function reset() {
    _armed = true
    _hasOrigin = false
    _originX = 0
    _originY = 0
  }

  function moved(item, mouse) {
    if (!item || !mouse) return false
    var ref = gate.referenceItem
    var pt = ref ? item.mapToItem(ref, mouse.x, mouse.y) : { x: mouse.x, y: mouse.y }
    if (!gate._armed) return true
    if (!gate._hasOrigin) {
      gate._originX = pt.x
      gate._originY = pt.y
      gate._hasOrigin = true
      return false
    }
    var dx = pt.x - gate._originX
    var dy = pt.y - gate._originY
    if (dx * dx + dy * dy >= gate.threshold * gate.threshold) {
      gate._armed = false
      return true
    }
    return false
  }
}
