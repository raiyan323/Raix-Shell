import QtQuick
import QtQuick.Controls

Slider {
    id: s
    required property var theme
    implicitHeight: 28

    background: Rectangle {
        x: s.leftPadding
        y: (s.height - height) / 2
        width: s.availableWidth
        height: 6
        radius: 3
        color: Qt.alpha(s.theme.foreground, 0.12)

        Rectangle {
            width: s.visualPosition * parent.width
            height: parent.height
            radius: 3
            color: s.theme.accent
        }
    }

    handle: Rectangle {
        x: s.leftPadding + s.visualPosition * (s.availableWidth - width)
        y: (s.height - height) / 2
        width: s.pressed ? 20 : 16
        height: width
        radius: width / 2
        color: s.theme.foreground
        border.width: 3
        border.color: s.theme.accent
    }
}
