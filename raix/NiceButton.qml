import QtQuick

Rectangle {
    id: b
    required property var theme
    property string text
    property bool selected: false
    signal clicked()

    implicitWidth: label.implicitWidth + 26
    implicitHeight: 32
    radius: 9
    color: selected ? theme.accent : Qt.alpha(theme.foreground, mouse.containsMouse ? 0.14 : 0.07)
    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        id: label
        anchors.centerIn: parent
        text: b.text
        color: b.selected ? b.theme.background : b.theme.foreground
        font.family: b.theme.font
        font.pixelSize: 13
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}
