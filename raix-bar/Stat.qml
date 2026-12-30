import QtQuick
import QtQuick.Layouts

GridLayout {
    id: stat

    property var bar
    property string icon
    property string value

    columns: bar.vertical ? 1 : 2
    columnSpacing: bar.iconSpacing
    rowSpacing: 0
    Layout.alignment: Qt.AlignCenter

    BarIcon { bar: stat.bar; text: stat.icon }
    BarLabel { bar: stat.bar; text: stat.value }
}
