import QtQuick
import qs.Commons
import qs.Commons as Commons

// One labelled usage bar: "RAM [██████░░░] 13.1/15.2G"
Item {
  id: meter
  property string label: ""
  property real fraction: 0
  property string detail: ""
  property color barColor: Commons.Color.accent
  implicitHeight: Math.max(labelText.implicitHeight, Style.space(10))
  width: parent ? parent.width : Style.space(300)

  Text {
    id: labelText
    width: Style.space(34)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: meter.label
    color: Commons.Color.muted
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    elide: Text.ElideRight
  }
  Rectangle {
    id: track
    anchors.left: labelText.right
    anchors.right: detailText.left
    anchors.rightMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    height: Style.space(6)
    radius: height / 2
    color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.12)
    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, meter.fraction))
      height: parent.height
      radius: parent.radius
      color: meter.barColor
      Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    }
  }
  Text {
    id: detailText
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(84)
    horizontalAlignment: Text.AlignRight
    textFormat: Text.PlainText
    text: meter.detail
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }
}
