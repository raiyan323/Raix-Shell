//@ pragma IconTheme Raix-Icons

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property int tab: 0
    property int selected: 0
    property bool powerOpen: false
    property point lastMouse

    readonly property var tabNames: ["Pinned", "Recent", "All apps"]
    readonly property bool list: cfg.view === "list"
    readonly property var allApps: Array.from(DesktopEntries.applications.values)
        .filter(a => a && a.name && !a.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var shown: {
        const q = search.text.trim().toLowerCase();
        if (q) {
            const info = a => [a.name, a.genericName, a.comment, a.keywords, a.categories].join(" ").toLowerCase();
            const rank = a => a.name.toLowerCase().startsWith(q) ? 0 : a.name.toLowerCase().includes(q) ? 1 : 2;
            return allApps.filter(a => q.split(/\s+/).every(w => info(a).includes(w)))
                          .sort((a, b) => rank(a) - rank(b));
        }
        if (tab === 0) return byIds(cfg.pinned);
        if (tab === 1) return byIds(cfg.recent);
        return allApps;
    }
    onShownChanged: selected = Math.max(0, Math.min(selected, shown.length - 1))

    function byIds(ids) {
        return Array.from(ids).map(id => allApps.find(a => a.id === id)).filter(Boolean);
    }
    function isPinned(id) { return Array.from(cfg.pinned).includes(id); }
    function togglePin(id) {
        const l = Array.from(cfg.pinned);
        cfg.pinned = l.includes(id) ? l.filter(x => x !== id) : l.concat(id);
    }
    function movePin(id, step) {
        const l = byIds(cfg.pinned).map(a => a.id);
        const from = l.indexOf(id), to = from + step;
        if (from < 0 || to < 0 || to >= l.length) return;
        l.splice(to, 0, l.splice(from, 1)[0]);
        cfg.pinned = l;
    }
    function launch(app) {
        if (!app) return;
        cfg.recent = [app.id].concat(Array.from(cfg.recent).filter(x => x !== app.id)).slice(0, cfg.recentLimit);
        if (app.runInTerminal)
            Quickshell.execDetached([cfg.terminal, "-e"].concat(Array.from(app.command)));
        else
            app.execute();
        if (cfg.closeOnLaunch) launcher.visible = false;
    }
    function openTab(i) {
        search.text = "";
        tab = i;
        selected = 0;
        powerOpen = false;
        search.forceActiveFocus();
    }
    function toggle() {
        launcher.visible = !launcher.visible;
        if (launcher.visible) {
            openTab(cfg.startTab);
            Qt.callLater(() => search.forceActiveFocus());
        }
    }
    // Build a fresh settings window every time
    function openSettings() {
        launcher.visible = false;
        settingsLoader.active = false;
        settingsLoader.active = true;
    }
    function move(step) {
        if (!shown.length) return;
        selected = Math.max(0, Math.min(shown.length - 1, selected + step));
        grid.positionViewAtIndex(selected, GridView.Contain);
    }
    function handleKey(e) {
        const k = e.key;
        const ctrl = e.modifiers & Qt.ControlModifier;
        const cols = Math.max(1, Math.floor(grid.width / grid.cellWidth));

        if (k === Qt.Key_Escape) {
            if (powerOpen) powerOpen = false;
            else if (search.text) search.text = "";
            else launcher.visible = false;
        }
        else if ((e.modifiers & Qt.AltModifier) && k >= Qt.Key_1 && k <= Qt.Key_9) launch(shown[k - Qt.Key_1]);
        else if (ctrl && k === Qt.Key_P) { if (shown[selected]) togglePin(shown[selected].id); }
        else if (ctrl && k === Qt.Key_L) cfg.view = list ? "grid" : "list";
        else if (k === Qt.Key_Tab) openTab((tab + 1) % 3);
        else if (k === Qt.Key_Backtab) openTab((tab + 2) % 3);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) launch(shown[selected]);
        else if (k === Qt.Key_Down) move(cols);
        else if (k === Qt.Key_Up) move(-cols);
        else if (k === Qt.Key_Left && !ctrl) { if (list) openTab((tab + 2) % 3); else move(-1); }
        else if (k === Qt.Key_Right && !ctrl) { if (list) openTab((tab + 1) % 3); else move(1); }
        else return;
        e.accepted = true;
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/launcher-state.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: cfg
            property var pinned: []
            property var recent: []
            property int recentLimit: 18
            property int startTab: 0
            property string view: "grid"
            property string position: "bottom"
            property bool numbers: true
            property bool names: true
            property bool descriptions: true
            property bool tabs: true
            property bool footer: true
            property bool closeOnLaunch: true
            property string terminal: "wezterm"
            property string userName: "Raiyan"
            property string font: "JetBrainsMono Nerd Font"
            property string background: "#171b22"
            property string foreground: "#e4e8ef"
            property string accent: "#aabccc"
            property real opacity: 0.94
            property real highlight: 0.22
            property int width: 640
            property int height: 520
            property int margin: 55
            property int padding: 18
            property int radius: 16
            property int border: 0
            property int columns: 6
            property int iconSize: 40
            property int rowHeight: 52
            property int fontSize: 14
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle() }
        function settings(): void { root.openSettings() }
    }

    LazyLoader {
        id: settingsLoader
        active: false

        LauncherSettings {
            theme: cfg
            app: root
            visible: true
        }
    }

    PanelWindow {
        id: launcher
        visible: false
        implicitWidth: cfg.width
        implicitHeight: cfg.height
        anchors { top: cfg.position === "top"; bottom: cfg.position === "bottom" }
        margins { top: cfg.margin; bottom: cfg.margin }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "raix-launcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            radius: cfg.radius
            color: Qt.alpha(cfg.background, cfg.opacity)
            border.width: cfg.border
            border.color: Qt.alpha(cfg.accent, 0.5)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: cfg.padding
                spacing: 12

                RowLayout {
                    spacing: 8
                    TextField {
                        id: search
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        leftPadding: 14
                        placeholderText: "Search apps..."
                        placeholderTextColor: Qt.alpha(cfg.foreground, 0.45)
                        color: cfg.foreground
                        font.family: cfg.font
                        font.pixelSize: cfg.fontSize
                        background: Rectangle { radius: 11; color: Qt.alpha(cfg.foreground, 0.07) }
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: event => root.handleKey(event)
                        onTextChanged: root.selected = 0
                    }
                    NiceButton {
                        theme: cfg
                        text: root.list ? "Grid" : "List"
                        implicitHeight: 44
                        onClicked: cfg.view = root.list ? "grid" : "list"
                    }
                }

                Row {
                    visible: cfg.tabs
                    spacing: 6
                    Repeater {
                        model: root.tabNames
                        delegate: NiceButton {
                            required property string modelData
                            required property int index
                            theme: cfg
                            text: modelData
                            selected: root.tab === index && !search.text
                            onClicked: root.openTab(index)
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.centerIn: parent
                        visible: !root.shown.length
                        text: search.text ? "No apps found"
                            : root.tab === 0 ? "Pin apps with ☆ in All apps"
                            : "Nothing here yet"
                        color: Qt.alpha(cfg.foreground, 0.55)
                        font.family: cfg.font
                        font.pixelSize: cfg.fontSize
                    }

                    GridView {
                        id: grid
                        anchors.fill: parent
                        clip: true
                        model: root.shown
                        cellWidth: root.list ? width : Math.floor(width / cfg.columns)
                        cellHeight: root.list ? cfg.rowHeight : cfg.iconSize + (cfg.names ? 50 : 24)
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            width: grid.cellWidth
                            height: grid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: 11
                                color: root.selected === cell.index ? Qt.alpha(cfg.accent, cfg.highlight) : "transparent"
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            GridLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.list ? 14 : 8
                                anchors.rightMargin: root.list ? 40 : 8
                                columns: root.list ? 2 : 1
                                columnSpacing: 12
                                rowSpacing: 6

                                Image {
                                    Layout.alignment: Qt.AlignCenter
                                    Layout.preferredWidth: root.list ? Math.min(cfg.iconSize, cfg.rowHeight - 14) : cfg.iconSize
                                    Layout.preferredHeight: Layout.preferredWidth
                                    sourceSize: Qt.size(96, 96)
                                    source: Quickshell.iconPath(cell.modelData.icon, "application-x-executable")
                                }
                                Column {
                                    visible: root.list || cfg.names
                                    Layout.fillWidth: true
                                    Text {
                                        width: parent.width
                                        text: cell.modelData.name
                                        elide: Text.ElideRight
                                        horizontalAlignment: root.list ? Text.AlignLeft : Text.AlignHCenter
                                        color: cfg.foreground
                                        font.family: cfg.font
                                        font.pixelSize: root.list ? cfg.fontSize : cfg.fontSize - 3
                                    }
                                    Text {
                                        visible: root.list && cfg.descriptions && text !== ""
                                        width: parent.width
                                        text: cell.modelData.comment || cell.modelData.genericName || ""
                                        elide: Text.ElideRight
                                        color: Qt.alpha(cfg.foreground, 0.55)
                                        font.family: cfg.font
                                        font.pixelSize: cfg.fontSize - 3
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: mouse => {
                                    const p = mapToItem(null, mouse.x, mouse.y);
                                    if (p.x !== root.lastMouse.x || p.y !== root.lastMouse.y) {
                                        root.lastMouse = p;
                                        root.selected = cell.index;
                                    }
                                }
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) root.togglePin(cell.modelData.id);
                                    else root.launch(cell.modelData);
                                }
                            }

                            Text {
                                x: 7
                                y: 5
                                visible: cfg.numbers && cell.index < 9
                                text: cell.index + 1
                                color: Qt.alpha(cfg.foreground, 0.4)
                                font.pixelSize: 10
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                y: root.list ? (parent.height - height) / 2 : 4
                                visible: root.selected === cell.index
                                text: root.isPinned(cell.modelData.id) ? "★" : "☆"
                                color: cfg.accent
                                font.pixelSize: 18
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    onClicked: root.togglePin(cell.modelData.id)
                                }
                            }
                        }
                    }
                }

                // ===== Footer: username, settings, power =====
                RowLayout {
                    visible: cfg.footer
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: Quickshell.env("USER")
                        color: cfg.foreground
                        font.family: cfg.font
                        font.pixelSize: cfg.fontSize
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    NiceButton {
                        theme: cfg
                        text: "󰒓"
                        onClicked: root.openSettings()
                    }
                    NiceButton {
                        theme: cfg
                        text: "󰐥"
                        selected: root.powerOpen
                        onClicked: root.powerOpen = !root.powerOpen
                    }
                }
            }

            // ===== Power box =====
            Rectangle {
                visible: root.powerOpen && cfg.footer
                z: 10
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: cfg.padding
                anchors.bottomMargin: cfg.padding + 40
                width: 160
                height: powerColumn.implicitHeight + 16
                radius: 12
                color: cfg.background
                border.width: 1
                border.color: Qt.alpha(cfg.foreground, 0.15)

                Column {
                    id: powerColumn
                    x: 8
                    y: 8
                    width: parent.width - 16
                    spacing: 6

                    Repeater {
                        model: [
                            { name: "󰌾  Lock", cmd: ["qs", "-c", "raix-lock"] },
                            { name: "󰐥  Shut down", cmd: ["systemctl", "poweroff"] },
                            { name: "󰜉  Restart", cmd: ["systemctl", "reboot"] }
                        ]
                        delegate: NiceButton {
                            required property var modelData
                            theme: cfg
                            width: powerColumn.width
                            text: modelData.name
                            onClicked: {
                                Quickshell.execDetached(modelData.cmd);
                                launcher.visible = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
