import QtQuick

Rectangle {
    id: sw
    required property var theme
    property bool checked
    signal toggled()

    implicitWidth: 44
    implicitHeight: 24
    radius: 12
    color: checked ? theme.accent : Qt.alpha(theme.foreground, 0.18)

    Rectangle {
        x: sw.checked ? 23 : 3
        y: 3
        width: 18
        height: 18
        radius: 9
        color: sw.checked ? sw.theme.background : sw.theme.foreground
        Behavior on x { NumberAnimation { duration: 130 } }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled()
    }
}
