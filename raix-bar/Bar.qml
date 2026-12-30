import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower

PanelWindow {
    id: root

    readonly property string position: extra.position
    readonly property bool vertical: position === "left" || position === "right"
    readonly property int thickness: vertical ? Math.max(barHeight, 44) : barHeight

    anchors {
        top: root.position !== "bottom"
        bottom: root.position !== "top"
        left: root.position !== "right"
        right: root.position !== "left"
    }
    margins {
        top: root.vertical ? root.sideMargin : root.topMargin
        bottom: root.vertical ? root.sideMargin : root.topMargin
        left: root.vertical ? root.topMargin : root.sideMargin
        right: root.vertical ? root.topMargin : root.sideMargin
    }
    implicitWidth: thickness
    implicitHeight: thickness
    exclusiveZone: thickness
    focusable: false
    color: "transparent"

    // ===== Settings from bar.json =====
    property color barColor: "#171b22"
    property real barOpacity: 0.85
    property color fontColor: "#e4e8ef"
    property int fontSize: 14
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int barHeight: 36
    property int barRadius: 0
    property int topMargin: 0
    property int sideMargin: 0
    property color borderColor: "#454d59"
    property int borderWidth: 0

    // ===== Theme =====
    readonly property bool separate: extra.separate
    readonly property int padding: extra.padding
    readonly property int itemSpacing: extra.spacing
    readonly property int blockGap: extra.gap
    readonly property color glass: Qt.rgba(barColor.r, barColor.g, barColor.b, barOpacity)
    readonly property color foreground: fontColor
    readonly property color muted: Qt.rgba(fontColor.r, fontColor.g, fontColor.b, 0.7)
    readonly property color separatorColor: "transparent"
    readonly property string barFont: fontFamily
    readonly property string iconFont: "JetBrainsMono Nerd Font"
    readonly property string logoFont: iconFont
    readonly property int iconSize: 16
    readonly property int logoSize: 20
    readonly property int iconSpacing: 4
    readonly property int trayIconSize: 16

    property var now: new Date()
    property string cpuUsage: "--%"
    property string ramUsage: "--%"
    property string cpuTemp: "--°C"

    function openBarSettings() {
        quickSettings.visible = false
        settingsLoader.active = false
        settingsLoader.active = true
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/bar.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.barColor = d.barColor ?? "#171b22";
                root.barOpacity = d.barOpacity ?? 0.85;
                root.fontColor = d.fontColor ?? "#e4e8ef";
                root.fontSize = d.fontSize ?? 14;
                root.fontFamily = d.fontFamily ?? "JetBrainsMono Nerd Font";
                root.barHeight = d.barHeight ?? 36;
                root.barRadius = d.barRadius ?? 0;
                root.topMargin = d.topMargin ?? 0;
                root.sideMargin = d.sideMargin ?? 0;
                root.borderColor = d.borderColor ?? "#454d59";
                root.borderWidth = d.borderWidth ?? 0;
            } catch (e) {
                console.warn("Raix Bar: config error:", e);
            }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/bar-layout.json"
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: extra
            property string position: "top"
            property bool separate: false
            property int padding: 12
            property int spacing: 14
            property int gap: 12
        }
    }

    LazyLoader {
        id: settingsLoader
        active: false
        BarSettings { visible: true }
    }

    Process {
        id: clipboardProcess
        command: ["qs", "-p", Quickshell.env("HOME") + "/.config/quickshell/raix-clipboard/shell.qml",
                  "ipc", "call", "clipboard", "toggle"]
    }

    Process {
        id: statsProcess
        command: ["bash", "-c", `
            read -r _ u n s i w q sq st _ < /proc/stat
            idle1=$((i + w)); total1=$((u + n + s + i + w + q + sq + st))
            sleep 1
            read -r _ u n s i w q sq st _ < /proc/stat
            idle2=$((i + w)); total2=$((u + n + s + i + w + q + sq + st))
            diff=$((total2 - total1)); cpu=0
            [ "$diff" -gt 0 ] && cpu=$((100 * (diff - idle2 + idle1) / diff))
            ram=$(awk '/MemTotal:/ {t=$2} /MemAvailable:/ {a=$2} END {printf "%d", (t-a)*100/t}' /proc/meminfo)
            temp="--"
            for d in /sys/class/hwmon/hwmon*; do
                read -r name < "$d/name"
                if [ "$name" = coretemp ] || [ "$name" = k10temp ]; then
                    read -r raw < "$d/temp1_input"; temp=$((raw / 1000)); break
                fi
            done
            echo "$cpu $ram $temp"
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(/\s+/);
                if (p.length !== 3) return;
                root.cpuUsage = p[0] + "%";
                root.ramUsage = p[1] + "%";
                root.cpuTemp = p[2] + "°C";
            }
        }
    }

    Timer {
        interval: 3000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: statsProcess.running = true
    }

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: root.now = new Date()
    }

    // Single background
    Rectangle {
        anchors.fill: parent
        visible: !root.separate
        radius: root.barRadius
        color: root.glass
        border.width: root.borderWidth
        border.color: root.borderColor
    }

    // ===== Start =====
    Block {
        bar: root
        contentWidth: startItems.implicitWidth
        contentHeight: startItems.implicitHeight

        Flex {
            id: startItems
            bar: root
            anchors.centerIn: parent

            BarIcon { bar: root; text: "󱄅"; font.pixelSize: root.logoSize }

            Flex {
                bar: root
                columnSpacing: 6
                rowSpacing: 6
                Layout.alignment: Qt.AlignCenter

                Repeater {
                    model: Hyprland.workspaces.values.filter(w => w.id > 0)

                    delegate: Rectangle {
                        id: ws
                        required property var modelData
                        readonly property int len: modelData.active ? 22 : 8

                        Layout.preferredWidth: root.vertical ? 8 : len
                        Layout.preferredHeight: root.vertical ? len : 8
                        Layout.alignment: Qt.AlignCenter
                        radius: Math.min(4, root.barRadius)
                        color: root.foreground
                        opacity: modelData.active ? 1 : 0.4

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ws.modelData.activate()
                        }
                    }
                }
            }

            RunningApps {
                visible: !root.vertical
                Layout.preferredWidth: implicitWidth
                Layout.preferredHeight: 30
                foreground: root.foreground
                iconSize: 20
                itemWidth: 30
                itemHeight: 30
            }
        }
    }

    // ===== Center =====
    Block {
        bar: root
        x: root.vertical ? 0 : (root.width - width) / 2
        y: root.vertical ? (root.height - height) / 2 : 0
        contentWidth: clockItems.implicitWidth
        contentHeight: clockItems.implicitHeight

        Flex {
            id: clockItems
            bar: root
            anchors.centerIn: parent

            BarIcon { bar: root; text: "󰔛" }
            BarLabel { bar: root; text: Qt.formatDateTime(root.now, root.vertical ? "hh\nmm" : "hh:mm") }
            BarLabel {
                bar: root
                text: Qt.formatDateTime(root.now, root.vertical ? "dd\nMMM" : "ddd, dd MMM")
                color: root.muted
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: calendarPopup.visible = !calendarPopup.visible
        }
    }

    // ===== End =====
    Block {
        bar: root
        x: root.vertical ? 0 : root.width - width
        y: root.vertical ? root.height - height : 0
        contentWidth: endItems.implicitWidth
        contentHeight: endItems.implicitHeight

        Flex {
            id: endItems
            bar: root
            anchors.centerIn: parent

            Stat { bar: root; icon: "󰻠"; value: root.cpuUsage }
            Stat { bar: root; icon: "󰍛"; value: root.ramUsage }
            Stat { bar: root; icon: "\uf2c9"; value: root.cpuTemp }

            Volume { Layout.preferredWidth: 22; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignCenter }
            Wifi { Layout.preferredWidth: 22; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignCenter }

            Repeater {
                model: SystemTray.items

                delegate: Image {
                    id: tray
                    required property var modelData
                    Layout.preferredWidth: root.trayIconSize
                    Layout.preferredHeight: root.trayIconSize
                    Layout.alignment: Qt.AlignCenter
                    source: modelData.icon
                    sourceSize: Qt.size(32, 32)

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            const item = tray.modelData;
                            if (item.hasMenu && (mouse.button === Qt.RightButton || item.onlyMenu)) {
                                const p = tray.mapToItem(null, 0, tray.height);
                                item.display(root, p.x, p.y);
                            } else {
                                item.activate();
                            }
                        }
                    }
                }
            }

            Stat {
                bar: root
                visible: UPower.displayDevice.isLaptopBattery
                icon: "󰁹"
                value: Math.round(UPower.displayDevice.percentage * 100) + "%"
            }

            Power { Layout.preferredWidth: 22; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignCenter }

            IconButton { bar: root; icon: "󰅍"; Layout.alignment: Qt.AlignCenter; onClicked: clipboardProcess.running = true }
            IconButton { bar: root; icon: "󰒓"; Layout.alignment: Qt.AlignCenter; onClicked: quickSettings.visible = !quickSettings.visible }
        }
    }

    Calendar { id: calendarPopup; bar: root }
    QuickSettings { id: quickSettings; bar: root }
}
