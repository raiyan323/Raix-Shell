import QtQuick.Layouts

GridLayout {
    property var bar

    columns: bar.vertical ? 1 : 100
    rows: bar.vertical ? 100 : 1
    flow: bar.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
    columnSpacing: bar.itemSpacing
    rowSpacing: bar.itemSpacing
}
