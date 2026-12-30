import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: 36
    implicitHeight: 36

    property bool open: false
    property bool enabledWifi: false
    property var networks: []
    property var saved: []
    property string askSsid: ""
    property string status: ""
    property string pendingSsid: ""
    property bool pendingNew: false
    property bool reveal: false

    readonly property var active: networks.find(n => n.inUse) ?? null
    readonly property var others: networks.filter(n => !n.inUse)

    // ===== Theme and bar position =====
    property var theme: ({})
    property string barPosition: "top"
    readonly property color dark: theme.popupBackground ?? "#171b22"
    readonly property color fg: theme.popupForeground ?? "#e4e8ef"
    readonly property color accent: theme.popupAccent ?? "#aabccc"
    readonly property color card: Qt.alpha(fg, 0.06)
    readonly property color dim: Qt.alpha(fg, 0.55)
    readonly property string uiFont: theme.popupFontFamily ?? "Inter"
    readonly property string iconFont: "JetBrainsMono Nerd Font"
    readonly property string dir: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/"

    FileView {
        id: themeFile
        path: root.dir + "system.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.theme = JSON.parse(themeFile.text()) } catch (e) {} }
    }
    FileView {
        id: layoutFile
        path: root.dir + "bar-layout.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.barPosition = JSON.parse(layoutFile.text()).position ?? "top" } catch (e) {} }
    }

    // ===== Logic =====
    function fields(line) {
        return (line.match(/(\\.|[^:])*(:|$)/g) || [])
            .map(f => f.replace(/:$/, "").replace(/\\(.)/g, "$1"));
    }
    function signalIcon(s) {
        return s >= 75 ? "󰤨" : s >= 50 ? "󰤥" : s >= 25 ? "󰤢" : "󰤟";
    }
    function scan(force) {
        list.command = ["env", "LC_ALL=C", "nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
                        "device", "wifi", "list", "--rescan", force ? "yes" : "auto"];
        list.running = true;
    }
    function refresh() {
        radio.running = true;
        profiles.running = true;
        scan(false);
    }
    function act(args, message) {
        if (action.running) return;
        status = message;
        action.command = ["env", "LC_ALL=C", "nmcli"].concat(args);
        action.running = true;
    }
    function connect(net) {
        if (!net || action.running) return;
        pendingSsid = net.ssid;
        pendingNew = !saved.includes(net.ssid);
        if (!pendingNew)
            act(["connection", "up", "id", net.ssid], "Connecting to " + net.ssid + "...");
        else if (net.security && net.security !== "--")
            askPassword(net.ssid);
        else
            act(["device", "wifi", "connect", net.ssid], "Connecting to " + net.ssid + "...");
    }
    function askPassword(ssid) {
        askSsid = ssid;
        reveal = false;
        pass.clear();
        Qt.callLater(() => pass.forceActiveFocus());
    }
    function submit() {
        if (!pass.text || action.running) return;
        pendingSsid = askSsid;
        pendingNew = !saved.includes(askSsid);
        act(["device", "wifi", "connect", askSsid, "password", pass.text], "Connecting...");
    }
    function show(value) {
        open = value;
        if (!value) return;
        askSsid = "";
        status = "";
        refresh();
    }

    Process {
        id: radio
        command: ["env", "LC_ALL=C", "nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.enabledWifi = text.trim() === "enabled" }
    }
    Process {
        id: profiles
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.saved = text.split("\n").map(l => root.fields(l))
                .filter(f => f[1] === "802-11-wireless").map(f => f[0])
        }
    }
    Process {
        id: list
        stdout: StdioCollector {
            onStreamFinished: {
                const best = {};
                for (const line of text.split("\n")) {
                    const f = root.fields(line);
                    if (!f[1]) continue;
                    const n = { ssid: f[1], signal: Number(f[2]), security: f[3], inUse: f[0] === "*" };
                    const old = best[n.ssid];
                    if (!old || n.inUse || (!old.inUse && n.signal > old.signal)) best[n.ssid] = n;
                }
                root.networks = Object.values(best).sort((a, b) => b.signal - a.signal);
            }
        }
    }
    Process {
        id: action
        stderr: StdioCollector { id: errors }
        onExited: code => {
            if (code === 0) {
                root.status = "";
                root.askSsid = "";
            } else {
                root.status = errors.text.trim() || "Something went wrong";
                if (root.pendingSsid) {
                    // Don't keep a profile with a wrong password
                    if (root.pendingNew)
                        Quickshell.execDetached(["nmcli", "connection", "delete", "id", root.pendingSsid]);
                    root.askPassword(root.pendingSsid);
                }
            }
            root.pendingSsid = "";
            later.restart();
        }
    }
    Timer { id: later; interval: 800; onTriggered: root.refresh() }
    Timer {
        interval: 10000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // ===== Bar button =====
    Text {
        anchors.centerIn: parent
        text: root.enabledWifi ? "󰤨" : "󰤭"
        color: root.fg
        font.family: root.iconFont
        font.pixelSize: 17
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.show(!root.open)
    }

    // ===== Popup =====
    PopupWindow {
        visible: root.open
        grabFocus: true
        onVisibleChanged: if (!visible) root.open = false

        anchor.item: root
        anchor.edges: root.barPosition === "bottom" ? Edges.Top
                    : root.barPosition === "left" ? Edges.Right
                    : root.barPosition === "right" ? Edges.Left : Edges.Bottom
        anchor.gravity: anchor.edges

        implicitWidth: 376
        implicitHeight: 456
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 8
            radius: root.theme.popupRadius ?? 22
            color: Qt.alpha(root.dark, root.theme.popupOpacity ?? 0.96)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // Header
                RowLayout {
                    spacing: 12

                    Column {
                        Layout.fillWidth: true
                        Text {
                            text: "Wi-Fi"
                            color: root.fg
                            font.family: root.uiFont
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: !root.enabledWifi ? "Off"
                                : root.active ? "Connected" : "Not connected"
                            color: root.dim
                            font.family: root.uiFont
                            font.pixelSize: 12
                        }
                    }

                    Text {
                        visible: root.enabledWifi
                        text: "󰑐"
                        color: root.dim
                        font.family: root.iconFont
                        font.pixelSize: 18
                        NumberAnimation on rotation {
                            running: list.running
                            from: 0; to: 360; duration: 800
                            loops: Animation.Infinite
                            alwaysRunToEnd: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.scan(true)
                        }
                    }

                    Rectangle {
                        implicitWidth: 46
                        implicitHeight: 26
                        radius: 13
                        color: root.enabledWifi ? root.accent : Qt.alpha(root.fg, 0.18)

                        Rectangle {
                            x: root.enabledWifi ? 23 : 3
                            y: 3
                            width: 20
                            height: 20
                            radius: 10
                            color: root.enabledWifi ? root.dark : root.fg
                            Behavior on x { NumberAnimation { duration: 140 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.act(["radio", "wifi", root.enabledWifi ? "off" : "on"], "Switching...")
                        }
                    }
                }

                // Connected network
                Rectangle {
                    visible: root.enabledWifi && root.active !== null
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: 16
                    color: root.accent

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 10
                        spacing: 12

                        Text {
                            text: root.signalIcon(root.active?.signal ?? 0)
                            color: root.dark
                            font.family: root.iconFont
                            font.pixelSize: 22
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                width: parent.width
                                text: root.active?.ssid ?? ""
                                elide: Text.ElideRight
                                color: root.dark
                                font.family: root.uiFont
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "Signal " + (root.active?.signal ?? 0) + "%"
                                color: Qt.alpha(root.dark, 0.7)
                                font.family: root.uiFont
                                font.pixelSize: 11
                            }
                        }
                        Rectangle {
                            implicitWidth: disconnectText.implicitWidth + 24
                            implicitHeight: 30
                            radius: 15
                            color: Qt.alpha(root.dark, 0.14)
                            Text {
                                id: disconnectText
                                anchors.centerIn: parent
                                text: "Disconnect"
                                color: root.dark
                                font.family: root.uiFont
                                font.pixelSize: 12
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.act(["connection", "down", "id", root.active.ssid], "Disconnecting...")
                            }
                        }
                    }
                }

                // Other networks
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.centerIn: parent
                        visible: !root.enabledWifi || root.others.length === 0
                        text: !root.enabledWifi ? "Turn on Wi-Fi to see networks"
                            : list.running ? "Looking for networks..." : "No other networks"
                        color: root.dim
                        font.family: root.uiFont
                        font.pixelSize: 13
                    }

                    ListView {
                        id: view
                        anchors.fill: parent
                        visible: root.enabledWifi
                        clip: true
                        spacing: 2
                        model: root.others
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool known: root.saved.includes(modelData.ssid)

                            width: view.width
                            height: 46
                            radius: 12
                            color: hover.hovered ? Qt.alpha(root.fg, 0.09) : "transparent"

                            HoverHandler { id: hover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.connect(row.modelData)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 12

                                Text {
                                    text: root.signalIcon(row.modelData.signal)
                                    color: root.fg
                                    font.family: root.iconFont
                                    font.pixelSize: 18
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: row.modelData.ssid
                                    elide: Text.ElideRight
                                    color: root.fg
                                    font.family: root.uiFont
                                    font.pixelSize: 13
                                }
                                Text {
                                    visible: row.known && !hover.hovered
                                    text: "Saved"
                                    color: root.dim
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                }
                                Text {
                                    visible: row.known && hover.hovered
                                    text: "Forget"
                                    color: "#ed8796"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -8
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.act(["connection", "delete", "id", row.modelData.ssid], "Removing...")
                                    }
                                }
                                Text {
                                    visible: !row.known && row.modelData.security !== ""
                                             && row.modelData.security !== "--"
                                    text: "󰌾"
                                    color: root.dim
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }

                // Password
                Rectangle {
                    visible: root.askSsid !== ""
                    Layout.fillWidth: true
                    implicitHeight: passColumn.implicitHeight + 24
                    radius: 16
                    color: root.card

                    ColumnLayout {
                        id: passColumn
                        x: 12
                        y: 12
                        width: parent.width - 24
                        spacing: 8

                        RowLayout {
                            Text {
                                Layout.fillWidth: true
                                text: root.askSsid
                                elide: Text.ElideRight
                                color: root.fg
                                font.family: root.uiFont
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "Cancel"
                                color: root.dim
                                font.family: root.uiFont
                                font.pixelSize: 12
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.askSsid = ""
                                }
                            }
                        }

                        RowLayout {
                            spacing: 8
                            TextField {
                                id: pass
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                rightPadding: 36
                                placeholderText: "Password"
                                placeholderTextColor: root.dim
                                echoMode: root.reveal ? TextInput.Normal : TextInput.Password
                                color: root.fg
                                background: Rectangle { radius: 10; color: Qt.alpha(root.dark, 0.6) }
                                onAccepted: root.submit()
                                Keys.onEscapePressed: root.askSsid = ""

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.reveal ? "󰈉" : "󰈈"
                                    color: root.dim
                                    font.family: root.iconFont
                                    font.pixelSize: 16
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.reveal = !root.reveal
                                    }
                                }
                            }
                            Rectangle {
                                implicitWidth: 64
                                implicitHeight: 36
                                radius: 10
                                color: root.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: action.running ? "..." : "Join"
                                    color: root.dark
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.submit()
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: root.status !== ""
                    Layout.fillWidth: true
                    text: root.status
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: root.dim
                    font.family: root.uiFont
                    font.pixelSize: 11
                }
            }
        }
    }
}