import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

PopupWindow {
    id: qs
    required property var bar

    implicitWidth: Math.max(300, settings.popupWidth)
    implicitHeight: content.implicitHeight + 36
    anchor.window: bar
    anchor.rect.x: bar.position === "left" ? bar.width + 8
                 : bar.position === "right" ? -implicitWidth - 8
                 : Math.max(0, bar.width - implicitWidth - 8)
    anchor.rect.y: bar.position === "top" ? bar.height + 8
                 : bar.position === "bottom" ? -implicitHeight - 8
                 : Math.max(0, bar.height - implicitHeight - 8)
    grabFocus: true
    color: "transparent"

    readonly property var defaults: ({
        popupBackground: "#171b22", popupOpacity: 0.95, popupForeground: "#e4e8ef",
        popupAccent: "#aabccc", popupRadius: 22, popupWidth: 340, popupFontFamily: "Inter"
    })
    property var settings: defaults

    readonly property color fg: settings.popupForeground
    readonly property color accent: settings.popupAccent
    readonly property color dark: settings.popupBackground
    readonly property color card: Qt.alpha(fg, 0.07)
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    property bool wifiOn: false
    property bool btOn: false
    property bool muted: false
    property bool hasBacklight: false
    property real volume: 0
    property real brightness: 0
    property string armed: ""

    function run(args) { Quickshell.execDetached(args) }

    function toggle(kind) {
        if (kind === "wifi") {
            run(["nmcli", "radio", "wifi", wifiOn ? "off" : "on"]);
            wifiOn = !wifiOn;
        } else {
            run(["bash", "-c", btOn ? "bluetoothctl power off"
                                    : "rfkill unblock bluetooth; bluetoothctl power on"]);
            btOn = !btOn;
        }
    }

    function setLevel(kind, v) {
        v = Math.max(0, Math.min(1, v));
        if (kind === "volume") {
            volume = v;
            muted = false;
            run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"]);
            run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", Math.round(v * 100) + "%"]);
        } else {
            brightness = Math.max(0.01, v);
            run(["brightnessctl", "-c", "backlight", "set", Math.round(brightness * 100) + "%"]);
        }
    }

    function refresh() {
        wifi.running = true;
        bluetooth.running = true;
        audio.running = true;
        light.running = true;
    }

    onVisibleChanged: if (visible) { armed = ""; refresh(); }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/system.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { qs.settings = Object.assign({}, qs.defaults, JSON.parse(file.text())); }
            catch (e) { qs.settings = qs.defaults; }
        }
    }

    Process {
        id: wifi
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: qs.wifiOn = text.trim() === "enabled" }
    }
    Process {
        id: bluetooth
        command: ["bluetoothctl", "show"]
        stdout: StdioCollector { onStreamFinished: qs.btOn = text.includes("Powered: yes") }
    }
    Process {
        id: audio
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/Volume:\s*([\d.]+)/);
                if (m) qs.volume = Math.min(1, Number(m[1]));
                qs.muted = text.includes("MUTED");
            }
        }
    }
    Process {
        id: light
        command: ["brightnessctl", "-c", "backlight", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/(\d+)%/);
                qs.hasBacklight = m !== null;
                if (m) qs.brightness = Number(m[1]) / 100;
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: qs.settings.popupRadius
        color: Qt.alpha(qs.dark, qs.settings.popupOpacity)

        ColumnLayout {
            id: content
            x: 18
            y: 18
            width: parent.width - 36
            spacing: 14

            RowLayout {
                spacing: 8
                Text {
                    Layout.fillWidth: true
                    text: Quickshell.env("USER")
                    color: qs.fg
                    font.family: qs.settings.popupFontFamily
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 34
                    radius: 17
                    color: qs.card
                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        color: qs.fg
                        font.family: qs.iconFont
                        font.pixelSize: 17
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: qs.bar.openBarSettings()
                    }
                }
            }

            RowLayout {
                spacing: 10
                Repeater {
                    model: ["wifi", "bt"]
                    delegate: Rectangle {
                        id: tile
                        required property string modelData
                        readonly property bool on: modelData === "wifi" ? qs.wifiOn : qs.btOn

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 74
                        radius: 16
                        color: on ? qs.accent : qs.card
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Column {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Text {
                                text: tile.modelData === "wifi" ? (tile.on ? "󰖩" : "󰖪")
                                                                : (tile.on ? "󰂯" : "󰂲")
                                color: tile.on ? qs.dark : qs.fg
                                font.family: qs.iconFont
                                font.pixelSize: 22
                            }
                            Text {
                                text: (tile.modelData === "wifi" ? "Wi-Fi" : "Bluetooth")
                                      + (tile.on ? "  On" : "  Off")
                                color: tile.on ? qs.dark : qs.fg
                                font.family: qs.settings.popupFontFamily
                                font.pixelSize: 12
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: qs.toggle(tile.modelData)
                        }
                    }
                }
            }

            Repeater {
                model: ["volume", "brightness"]
                delegate: Rectangle {
                    id: slider
                    required property string modelData
                    readonly property bool sound: modelData === "volume"
                    readonly property real level: sound ? (qs.muted ? 0 : qs.volume) : qs.brightness

                    visible: sound || qs.hasBacklight
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: 14
                    color: qs.card

                    Rectangle {
                        width: slider.level > 0 ? Math.max(42, slider.width * slider.level) : 0
                        height: parent.height
                        radius: 14
                        color: qs.accent
                    }
                    MouseArea {
                        anchors.fill: parent
                        onPressed: mouse => qs.setLevel(slider.modelData, mouse.x / width)
                        onPositionChanged: mouse => qs.setLevel(slider.modelData, mouse.x / width)
                    }
                    Text {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: !slider.sound ? "󰃠" : qs.muted ? "󰖁" : "󰕾"
                        color: slider.level > 0 ? qs.dark : qs.fg
                        font.family: qs.iconFont
                        font.pixelSize: 18

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -10
                            enabled: slider.sound
                            onClicked: {
                                qs.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
                                qs.muted = !qs.muted;
                            }
                        }
                    }
                }
            }

            RowLayout {
                Repeater {
                    model: [
                        { name: "Lock", icon: "󰌾", cmd: ["qs", "-c", "lock"] },
                        { name: "Log out", icon: "󰍃", cmd: ["hyprctl", "dispatch", "exit"] },
                        { name: "Restart", icon: "󰜉", cmd: ["systemctl", "reboot"] },
                        { name: "Shut down", icon: "󰐥", cmd: ["systemctl", "poweroff"] }
                    ]
                    delegate: Item {
                        id: power
                        required property var modelData
                        readonly property bool armed: qs.armed === modelData.name

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 66

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 44
                            height: 44
                            radius: 22
                            color: power.armed ? "#ed8796" : qs.card
                            Text {
                                anchors.centerIn: parent
                                text: power.modelData.icon
                                color: power.armed ? qs.dark : qs.fg
                                font.family: qs.iconFont
                                font.pixelSize: 19
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            text: power.armed ? "Confirm" : power.modelData.name
                            color: Qt.alpha(qs.fg, 0.7)
                            font.family: qs.settings.popupFontFamily
                            font.pixelSize: 11
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (power.modelData.name !== "Lock" && !power.armed) {
                                    qs.armed = power.modelData.name;
                                    return;
                                }
                                qs.visible = false;
                                qs.run(power.modelData.cmd);
                            }
                        }
                    }
                }
            }
        }
    }
}