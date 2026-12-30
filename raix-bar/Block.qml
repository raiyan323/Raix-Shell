import QtQuick

Rectangle {
    property var bar
    property real contentWidth
    property real contentHeight

    width: bar.vertical ? bar.thickness : contentWidth + bar.padding * 2
    height: bar.vertical ? contentHeight + bar.padding * 2 : bar.thickness
    radius: bar.barRadius
    color: bar.separate ? bar.glass : "transparent"
    border.width: bar.separate ? bar.borderWidth : 0
    border.color: bar.borderColor
}
