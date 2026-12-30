import QtQuick
import QtQuick.Layouts

Item {
    id: button

    property var bar
    property string icon
    signal clicked()

    Layout.preferredWidth: 22
    Layout.preferredHeight: 28

    Text {
        anchors.centerIn: parent
        text: button.icon
        color: button.bar.foreground
        font.family: button.bar.iconFont
        font.pixelSize: button.bar.iconSize
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
