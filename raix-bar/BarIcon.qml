import QtQuick
import QtQuick.Layouts

Text {
    property var bar

    color: bar.foreground
    font.family: bar.iconFont
    font.pixelSize: bar.iconSize
    Layout.alignment: Qt.AlignCenter
}
