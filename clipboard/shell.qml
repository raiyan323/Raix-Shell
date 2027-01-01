import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property bool opened: false
    property var history: []
    property int selected: 0

    readonly property var cards: {
        const norm = t => t.replace(/\s+/g, " ").trim();
        const pins = Array.from(store.pins);
        const pinned = pins.map(t => ({ pinned: true, value: t, label: t }));
        const recent = history
            .map(e => ({ pinned: false, value: e, label: e.substring(e.indexOf("\t") + 1) }))
            .filter(c => !pins.some(t => norm(t) === norm(c.label)));
        return pinned.concat(recent);
    }
    onCardsChanged: selected = Math.max(0, Math.min(selected, cards.length - 1))

    // ===== Theme =====
    property var config: ({})
    readonly property color bg: config.background ?? "#202124"
    readonly property color fg: config.foreground ?? "#f1f3f4"
    readonly property color accent: config.accent ?? "#8ab4f8"
    readonly property string font: config.fontFamily ?? "Inter"
    readonly property string dir: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/"

    FileView {
        id: configFile
        path: root.dir + "clipboard.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.config = JSON.parse(configFile.text()) } catch (e) {} }
    }

    FileView {
        path: root.dir + "clipboard-pins.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: store
            property var pins: []
        }
    }

    // ===== Actions =====
    function toggle() {
        opened = !opened;
        if (!opened) return;
        selected = 0;
        loader.running = true;
        Qt.callLater(() => { keys.forceActiveFocus(); view.positionViewAtBeginning(); });
    }

    // Copy, close, then paste into the window you came from
    function paste(card) {
        if (!card) return;
        const source = card.pinned ? 'printf "%s" "$1"' : 'printf "%s" "$1" | cliphist decode';
        const script = source + ' | wl-copy; sleep 0.25; '
            + 'if hyprctl activewindow | grep -qiE "class: .*(wezterm|kitty|alacritty|foot|ghostty)"; '
            + 'then wtype -M ctrl -M shift -k v; else wtype -M ctrl -k v; fi';
        opened = false;
        Quickshell.execDetached(["bash", "-c", script, "paste", card.value]);
    }

    function togglePin(card) {
        if (card.pinned) {
            store.pins = Array.from(store.pins).filter(t => t !== card.value);
        } else if (!decoder.running) {
            decoder.command = ["bash", "-c", 'printf "%s" "$1" | cliphist decode', "pin", card.value];
            decoder.running = true;
        }
    }

    function remove(card) {
        if (!card) return;
        if (card.pinned) { togglePin(card); return; }
        Quickshell.execDetached(["bash", "-c", 'printf "%s\n" "$1" | cliphist delete', "del", card.value]);
        history = history.filter(e => e !== card.value);
    }

    function clearAll() {
        Quickshell.execDetached(["bash", "-c", 'cliphist wipe; rm -rf "$XDG_RUNTIME_DIR/raix-clip"']);
        history = [];
    }

    function move(step) {
        selected = Math.max(0, Math.min(cards.length - 1, selected + step));
        view.positionViewAtIndex(selected, ListView.Contain);
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.toggle() }
    }

    Process {
        id: loader
        command: ["cliphist", "-preview-width", "300", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.history = text.split("\n").filter(l => l.includes("\t"))
        }
    }

    Process {
        id: decoder
        stdout: StdioCollector {
            onStreamFinished: {
                if (text && !Array.from(store.pins).includes(text))
                    store.pins = [text].concat(Array.from(store.pins));
            }
        }
    }

    // ===== Window =====
    PanelWindow {
        visible: root.opened
        anchors { bottom: true; right: true }
        margins { bottom: 12; right: 12 }
        implicitWidth: 380
        implicitHeight: 520
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "raix-clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: root.bg
            border.width: 1
            border.color: Qt.alpha(root.fg, 0.12)

            Item {
                id: keys
                focus: true
                Keys.onEscapePressed: root.opened = false
                Keys.onDownPressed: root.move(1)
                Keys.onUpPressed: root.move(-1)
                Keys.onReturnPressed: root.paste(root.cards[root.selected])
                Keys.onDeletePressed: root.remove(root.cards[root.selected])
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Text {
                        Layout.fillWidth: true
                        text: "Clipboard"
                        color: root.fg
                        font.family: root.font
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    Rectangle {
                        implicitWidth: clearText.implicitWidth + 22
                        implicitHeight: 30
                        radius: 6
                        color: Qt.alpha(root.fg, clearMouse.containsMouse ? 0.16 : 0.08)
                        Text {
                            id: clearText
                            anchors.centerIn: parent
                            text: "Clear all"
                            color: root.fg
                            font.family: root.font
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearAll()
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.centerIn: parent
                        visible: root.cards.length === 0
                        text: "Nothing here\nCopy something and it will appear"
                        horizontalAlignment: Text.AlignHCenter
                        color: Qt.alpha(root.fg, 0.55)
                        font.family: root.font
                        font.pixelSize: 13
                    }

                    ListView {
                        id: view
                        anchors.fill: parent
                        clip: true
                        spacing: 8
                        model: root.cards
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            required property int index
                            readonly property bool image: !modelData.pinned
                                && modelData.label.startsWith("[[ binary data")
                            readonly property string thumb: Quickshell.env("XDG_RUNTIME_DIR")
                                + "/raix-clip/" + modelData.value.split("\t")[0]

                            width: view.width
                            height: image ? 130 : Math.max(76, body.implicitHeight + 24)
                            radius: 8
                            color: Qt.alpha(root.fg, hover.hovered ? 0.11 : 0.06)
                            border.width: root.selected === index ? 2 : 0
                            border.color: root.accent

                            HoverHandler {
                                id: hover
                                onHoveredChanged: if (hovered) root.selected = card.index
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.paste(card.modelData)
                            }

                            Text {
                                id: body
                                visible: !card.image
                                x: 12
                                y: 12
                                width: parent.width - 58
                                text: card.modelData.label.substring(0, 300)
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                color: root.fg
                                font.family: root.font
                                font.pixelSize: 13
                            }

                            Process {
                                running: card.image
                                command: ["bash", "-c",
                                    'mkdir -p "$(dirname "$2")"; printf "%s" "$1" | cliphist decode > "$2"',
                                    "thumb", card.modelData.value, card.thumb]
                                onExited: picture.source = "file://" + card.thumb
                            }
                            Image {
                                id: picture
                                visible: card.image
                                anchors.fill: parent
                                anchors.margins: 10
                                anchors.rightMargin: 46
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                            }

                            Column {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                y: 8
                                spacing: 4

                                Text {
                                    width: 26
                                    height: 26
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: "󰅖"
                                    color: Qt.alpha(root.fg, 0.7)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    visible: !card.modelData.pinned
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.remove(card.modelData)
                                    }
                                }
                                Text {
                                    width: 26
                                    height: 26
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: card.modelData.pinned ? "󰐃" : "󰤱"
                                    color: card.modelData.pinned ? root.accent : Qt.alpha(root.fg, 0.7)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 15
                                    visible: !card.image
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.togglePin(card.modelData)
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