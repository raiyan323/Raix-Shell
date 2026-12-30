import QtQuick
import QtQuick.Layouts

Text {
    property var bar

    color: bar.foreground
    font.family: bar.barFont
    font.pixelSize: bar.vertical ? Math.min(11, bar.fontSize) : bar.fontSize
    horizontalAlignment: Text.AlignHCenter
    Layout.alignment: Qt.AlignCenter
}
