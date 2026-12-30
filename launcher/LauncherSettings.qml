import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

FloatingWindow {
    id: win

    required property var theme
    required property var app
    property int page: 0

    readonly property var pages: [
        [ // General
            { key: "view", label: "View", options: ["grid", "list"] },
            { key: "position", label: "Position", options: ["top", "center", "bottom"] },
            { key: "startTab", label: "Opens on", options: [0, 1, 2], names: ["Pinned", "Recent", "All"] },
            { key: "numbers", label: "App numbers" },
            { key: "names", label: "Names in grid" },
            { key: "descriptions", label: "Descriptions in list" },
            { key: "tabs", label: "Show tabs" },
            { key: "footer", label: "Show bottom buttons" },
            { key: "closeOnLaunch", label: "Close after opening an app" },
            { key: "recentLimit", label: "Recent apps kept", min: 6, max: 36, step: 1 },
            { key: "userName", label: "Your name", input: true },
            { key: "terminal", label: "Terminal", input: true }
        ],
        [ // Layout
            { key: "width", label: "Width", min: 460, max: 1200, step: 10 },
            { key: "height", label: "Height", min: 360, max: 900, step: 10 },
            { key: "margin", label: "Edge distance", min: 0, max: 300, step: 5 },
            { key: "padding", label: "Padding", min: 8, max: 40, step: 1 },
            { key: "radius", label: "Corner radius", min: 0, max: 40, step: 1 },
            { key: "border", label: "Border", min: 0, max: 5, step: 1 },
            { key: "columns", label: "Grid columns", min: 3, max: 9, step: 1 },
            { key: "iconSize", label: "Icon size", min: 24, max: 72, step: 2 },
            { key: "rowHeight", label: "List row height", min: 40, max: 80, step: 2 },
            { key: "fontSize", label: "Text size", min: 11, max: 22, step: 1 }
        ],
        [ // Colors
            { key: "background", label: "Background", input: true, color: true },
            { key: "foreground", label: "Text", input: true, color: true },
            { key: "accent", label: "Accent", input: true, color: true },
            { key: "opacity", label: "Opacity", min: 0.3, max: 1, step: 0.02 },
            { key: "highlight", label: "Selection strength", min: 0.1, max: 0.6, step: 0.02 },
            { key: "font", label: "Font", input: true }
        ]
    ]

    visible: false
    title: "Launcher settings"
    implicitWidth: 760
    implicitHeight: 580
    color: theme.background

    RowLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 18

        ColumnLayout {
            Layout.preferredWidth: 130
            Layout.maximumWidth: 130
            spacing: 6
            Repeater {
                model: ["General", "Layout", "Colors", "Pinned apps"]
                delegate: NiceButton {
                    required property string modelData
                    required property int index
                    theme: win.theme
                    Layout.fillWidth: true
                    text: modelData
                    selected: win.page === index
                    onClicked: win.page = index
                }
            }
            Item { Layout.fillHeight: true }
            NiceButton { theme: win.theme; Layout.fillWidth: true; text: "Done"; onClicked: win.visible = false }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            // Theme presets
            Row {
                visible: win.page === 2
                spacing: 6
                Repeater {
                    model: [
                        { name: "Slate", bg: "#171b22", fg: "#e4e8ef", ac: "#aabccc" },
                        { name: "Black", bg: "#000000", fg: "#ffffff", ac: "#ffffff" },
                        { name: "Rose", bg: "#191724", fg: "#e0def4", ac: "#ebbcba" },
                        { name: "Light", bg: "#f2f3f5", fg: "#1c2028", ac: "#3b5b8c" }
                    ]
                    delegate: NiceButton {
                        required property var modelData
                        theme: win.theme
                        text: modelData.name
                        onClicked: {
                            win.theme.background = modelData.bg;
                            win.theme.foreground = modelData.fg;
                            win.theme.accent = modelData.ac;
                        }
                    }
                }
            }

            ListView {
                visible: win.page < 3
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: win.page < 3 ? win.pages[win.page] : []

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: ListView.view.width
                    height: 46
                    radius: 10
                    color: Qt.alpha(win.theme.foreground, 0.05)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.label
                            color: win.theme.foreground
                            font.family: win.theme.font
                            font.pixelSize: 13
                        }

                        // Choice buttons
                        Repeater {
                            model: row.modelData.options ?? []
                            delegate: NiceButton {
                                required property var modelData
                                required property int index
                                theme: win.theme
                                text: row.modelData.names ? row.modelData.names[index] : modelData
                                selected: win.theme[row.modelData.key] === modelData
                                onClicked: win.theme[row.modelData.key] = modelData
                            }
                        }

                        NiceSlider {
                            visible: row.modelData.max !== undefined
                            theme: win.theme
                            Layout.preferredWidth: 220
                            from: row.modelData.min ?? 0
                            to: row.modelData.max ?? 1
                            stepSize: row.modelData.step ?? 1
                            value: visible ? win.theme[row.modelData.key] : 0
                            onMoved: win.theme[row.modelData.key] = Number(value.toFixed(2))
                        }
                        Text {
                            visible: row.modelData.max !== undefined
                            Layout.preferredWidth: 40
                            text: visible ? Number(Number(win.theme[row.modelData.key]).toFixed(2)) : ""
                            color: win.theme.accent
                            font.pixelSize: 12
                        }

                        NiceSwitch {
                            visible: !row.modelData.options && !row.modelData.input && row.modelData.max === undefined
                            theme: win.theme
                            checked: visible && win.theme[row.modelData.key]
                            onToggled: win.theme[row.modelData.key] = !win.theme[row.modelData.key]
                        }

                        Rectangle {
                            visible: row.modelData.color === true
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: 7
                            color: visible ? win.theme[row.modelData.key] : "transparent"
                            border.color: win.theme.foreground
                        }
                        TextField {
                            visible: row.modelData.input === true
                            Layout.preferredWidth: 220
                            text: visible ? win.theme[row.modelData.key] : ""
                            color: win.theme.foreground
                            font.pixelSize: 12
                            background: Rectangle { radius: 8; color: Qt.alpha(win.theme.foreground, 0.08) }
                            onEditingFinished: {
                                const v = text.trim();
                                if (v && (!row.modelData.color || /^#[0-9a-fA-F]{6}$/.test(v)))
                                    win.theme[row.modelData.key] = v;
                            }
                        }
                    }
                }
            }

            // Pinned apps
            ColumnLayout {
                visible: win.page === 3
                Layout.fillHeight: true
                spacing: 8

                TextField {
                    id: finder
                    Layout.fillWidth: true
                    placeholderText: "Find an app to pin or unpin..."
                    color: win.theme.foreground
                    placeholderTextColor: Qt.alpha(win.theme.foreground, 0.45)
                    background: Rectangle { radius: 9; color: Qt.alpha(win.theme.foreground, 0.08) }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 5
                    model: finder.text
                        ? win.app.allApps.filter(a => a.name.toLowerCase().includes(finder.text.toLowerCase()))
                        : win.app.byIds(win.theme.pinned)

                    delegate: RowLayout {
                        id: pinRow
                        required property var modelData
                        width: ListView.view.width

                        Text {
                            Layout.fillWidth: true
                            text: pinRow.modelData.name
                            color: win.theme.foreground
                            font.family: win.theme.font
                        }
                        NiceButton { theme: win.theme; visible: !finder.text; text: "↑"; onClicked: win.app.movePin(pinRow.modelData.id, -1) }
                        NiceButton { theme: win.theme; visible: !finder.text; text: "↓"; onClicked: win.app.movePin(pinRow.modelData.id, 1) }
                        NiceButton {
                            theme: win.theme
                            text: win.app.isPinned(pinRow.modelData.id) ? "Unpin" : "Pin"
                            onClicked: win.app.togglePin(pinRow.modelData.id)
                        }
                    }
                }
                NiceButton { theme: win.theme; text: "Clear recent apps"; onClicked: win.theme.recent = [] }
            }
        }
    }
}
