import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win

    property int page: 0
    readonly property string dir: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/"
    readonly property var swatches: ["#000000", "#171b22", "#191724", "#303843", "#f2f3f5", "#ffffff", "#aabccc", "#ebbcba"]

    readonly property var pages: [
        [ // Layout
            { store: layout, key: "position", label: "Position", options: ["top", "bottom", "left", "right"] },
            { store: layout, key: "separate", label: "Separate backgrounds" },
            { store: look, key: "barHeight", label: "Bar size", min: 24, max: 80, step: 1 },
            { store: look, key: "topMargin", label: "Edge margin", min: 0, max: 40, step: 1 },
            { store: look, key: "sideMargin", label: "End margin", min: 0, max: 100, step: 2 },
            { store: layout, key: "padding", label: "Inner padding", min: 0, max: 40, step: 1 },
            { store: layout, key: "spacing", label: "Item spacing", min: 0, max: 30, step: 1 },
            { store: layout, key: "gap", label: "Block gap", min: 0, max: 60, step: 1 }
        ],
        [ // Look
            { store: look, key: "barColor", label: "Background", color: true },
            { store: look, key: "barOpacity", label: "Opacity", min: 0, max: 1, step: 0.02 },
            { store: look, key: "barRadius", label: "Corner radius", min: 0, max: 40, step: 1 },
            { store: look, key: "borderWidth", label: "Border width", min: 0, max: 5, step: 1 },
            { store: look, key: "borderColor", label: "Border color", color: true }
        ],
        [ // Text
            { store: look, key: "fontColor", label: "Text color", color: true },
            { store: look, key: "fontSize", label: "Text size", min: 8, max: 24, step: 1 },
            { store: look, key: "fontFamily", label: "Font", options: ["JetBrainsMono Nerd Font", "Inter", "Noto Sans"] }
        ]
    ]

    title: "Bar settings"
    implicitWidth: 780
    implicitHeight: 560
    color: ui.background

    QtObject {
        id: ui
        property color background: "#171b22"
        property color foreground: "#e4e8ef"
        property color accent: "#aabccc"
        property string font: "JetBrainsMono Nerd Font"
    }

    FileView {
        path: win.dir + "bar.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: look
            property string barColor: "#171b22"
            property real barOpacity: 0.85
            property string fontColor: "#e4e8ef"
            property int fontSize: 14
            property string fontFamily: "JetBrainsMono Nerd Font"
            property int barHeight: 36
            property int barRadius: 0
            property int topMargin: 0
            property int sideMargin: 0
            property string borderColor: "#454d59"
            property int borderWidth: 0
        }
    }

    FileView {
        path: win.dir + "bar-layout.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: layout
            property string position: "top"
            property bool separate: false
            property int padding: 12
            property int spacing: 14
            property int gap: 12
        }
    }

    function style(radius, top, side, border, separate) {
        look.barRadius = radius;
        look.topMargin = top;
        look.sideMargin = side;
        look.borderWidth = border;
        layout.separate = separate;
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 18

        ColumnLayout {
            Layout.preferredWidth: 130
            Layout.maximumWidth: 130
            spacing: 6

            Repeater {
                model: ["Layout", "Look", "Text"]
                delegate: NiceButton {
                    required property string modelData
                    required property int index
                    theme: ui
                    Layout.fillWidth: true
                    text: modelData
                    selected: win.page === index
                    onClicked: win.page = index
                }
            }
            Item { Layout.fillHeight: true }
            NiceButton { theme: ui; Layout.fillWidth: true; text: "Done"; onClicked: win.visible = false }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            Row {
                spacing: 6
                NiceButton { theme: ui; text: "Flat"; onClicked: win.style(0, 0, 0, 0, false) }
                NiceButton { theme: ui; text: "Floating"; onClicked: win.style(14, 6, 10, 1, false) }
                NiceButton { theme: ui; text: "Islands"; onClicked: win.style(18, 4, 12, 1, true) }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: win.pages[win.page]

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: ListView.view.width
                    height: modelData.color ? 80 : 46
                    radius: 10
                    color: Qt.alpha(ui.foreground, 0.05)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.label
                                color: ui.foreground
                                font.family: ui.font
                                font.pixelSize: 13
                            }

                            Repeater {
                                model: row.modelData.options ?? []
                                delegate: NiceButton {
                                    required property string modelData
                                    theme: ui
                                    text: modelData.replace(" Nerd Font", "")
                                    selected: row.modelData.store[row.modelData.key] === modelData
                                    onClicked: row.modelData.store[row.modelData.key] = modelData
                                }
                            }

                            NiceSlider {
                                visible: row.modelData.max !== undefined
                                theme: ui
                                Layout.preferredWidth: 230
                                from: row.modelData.min ?? 0
                                to: row.modelData.max ?? 1
                                stepSize: row.modelData.step ?? 1
                                value: visible ? row.modelData.store[row.modelData.key] : 0
                                onMoved: row.modelData.store[row.modelData.key] = Number(value.toFixed(2))
                            }
                            Text {
                                visible: row.modelData.max !== undefined
                                Layout.preferredWidth: 40
                                text: visible ? Number(Number(row.modelData.store[row.modelData.key]).toFixed(2)) : ""
                                color: ui.accent
                                font.pixelSize: 12
                            }

                            NiceSwitch {
                                visible: !row.modelData.options && !row.modelData.color && row.modelData.max === undefined
                                theme: ui
                                checked: visible && row.modelData.store[row.modelData.key]
                                onToggled: row.modelData.store[row.modelData.key] = !row.modelData.store[row.modelData.key]
                            }

                            TextField {
                                visible: row.modelData.color === true
                                Layout.preferredWidth: 110
                                text: visible ? row.modelData.store[row.modelData.key] : ""
                                color: ui.foreground
                                font.pixelSize: 12
                                background: Rectangle { radius: 8; color: Qt.alpha(ui.foreground, 0.08) }
                                onEditingFinished: {
                                    const v = text.trim();
                                    if (/^#[0-9a-fA-F]{6}$/.test(v))
                                        row.modelData.store[row.modelData.key] = v;
                                }
                            }
                        }

                        Row {
                            visible: row.modelData.color === true
                            spacing: 8

                            Repeater {
                                model: win.swatches
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 24
                                    height: 24
                                    radius: 12
                                    color: modelData
                                    border.width: row.modelData.color && row.modelData.store[row.modelData.key] === modelData ? 3 : 1
                                    border.color: ui.accent

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: row.modelData.store[row.modelData.key] = parent.modelData
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
