import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

PopupWindow {
    id: qs

    required property var bar

    implicitWidth: popupWidth
    implicitHeight: (confirming ? confirmBox.implicitHeight : content.implicitHeight) + 36

    // Follow the bar position
    anchor.window: bar
    anchor.rect.x: bar.position === "left" ? bar.width + 6
                 : bar.position === "right" ? -implicitWidth - 6
                 : Math.max(0, bar.width - implicitWidth)
    anchor.rect.y: bar.position === "top" ? bar.height + 6
                 : bar.position === "bottom" ? -implicitHeight - 6
                 : Math.max(0, bar.height - implicitHeight)
    anchor.rect.width: 1
    anchor.rect.height: 1

    grabFocus: true
    color: "transparent"

    // ===== Settings =====
    property var defaults: ({
        popupBackground: "#171b22",
        popupOpacity: 0.92,
        popupSurface: "#222a34",
        popupHover: "#303b49",
        popupBorderColor: "#454d59",
        popupForeground: "#e4e8ef",
        popupMuted: "#aab2be",
        popupAccent: "#aabccc",
        popupRadius: 22,
        popupBorderWidth: 1,
        popupWidth: 360,
        popupButtonRadius: 14,
        popupButtonHeight: 62,
        popupFontFamily: "Inter",
        popupFontSize: 13,
        popupIconSize: 22
    })
    property var settings: defaults

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/raix-settings/system.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                qs.settings = Object.assign({}, qs.defaults, JSON.parse(settingsFile.text()));
            } catch (e) {
                qs.settings = qs.defaults;
            }
        }
    }

    // ===== Theme =====
    readonly property color bg: Qt.alpha(settings.popupBackground,
        Math.max(0, Math.min(1, settings.popupOpacity)))
    readonly property color surface: settings.popupSurface
    readonly property color hover: settings.popupHover
    readonly property color active: settings.popupAccent
    readonly property color fg: settings.popupForeground
    readonly property color muted: settings.popupMuted
    readonly property color line: settings.popupBorderColor
    readonly property color danger: "#ed8796"
    readonly property string uiFont: settings.popupFontFamily
    readonly property string iconFont: "JetBrainsMono Nerd Font"
    readonly property int popupWidth: Math.max(280, Math.min(600, settings.popupWidth))
    readonly property int popupRadius: Math.max(0, settings.popupRadius)
    readonly property int popupBorderWidth: Math.max(0, settings.popupBorderWidth)
    readonly property int fontSize: Math.max(8, settings.popupFontSize)
    readonly property int iconSize: Math.max(12, settings.popupIconSize)
    readonly property int buttonRadius: Math.max(0, settings.popupButtonRadius)
    readonly property int buttonHeight: Math.max(30, settings.popupButtonHeight)

    // ===== State =====
    property bool wifiOn: false
    property bool btOn: false
    property bool mutedAudio: false
    property bool hasBacklight: false
    property real volume: 0
    property real brightness: 0
    property bool confirming: false
    property string confirmTitle: ""
    property string confirmIcon: ""
    property var confirmArgs: []

    // ===== Functions =====
    function run(args) {
        Quickshell.execDetached(args);
    }

    function closePopup() {
        confirming = false;
        visible = false;
    }

    function refresh() {
        wifi.running = true;
        bluetooth.running = true;
        audio.running = true;
        light.running = true;
    }

    function toggleWifi() {
        run(["nmcli", "radio", "wifi", wifiOn ? "off" : "on"]);
        wifiOn = !wifiOn;
    }

    function toggleBluetooth() {
        run(["bash", "-c", btOn ? "bluetoothctl power off"
                                : "rfkill unblock bluetooth; bluetoothctl power on"]);
        btOn = !btOn;
    }

    function toggleMute() {
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        mutedAudio = !mutedAudio;
    }

    function setVolume(v) {
        volume = Math.max(0, Math.min(1, v));
        if (mutedAudio) {
            run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"]);
            mutedAudio = false;
        }
        run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", Math.round(volume * 100) + "%"]);
    }

    function setBrightness(v) {
        brightness = Math.max(0.01, Math.min(1, v));
        run(["brightnessctl", "-c", "backlight", "set", Math.round(brightness * 100) + "%"]);
    }

    function powerAction(title, symbol, args) {
        confirmTitle = title;
        confirmIcon = symbol;
        confirmArgs = args;
        confirming = true;
    }

    function executePower() {
        const args = confirmArgs;
        closePopup();
        if (args.length > 0) run(args);
    }

    onVisibleChanged: {
        if (visible) {
            confirming = false;
            refresh();
        }
    }

    // ===== System processes =====
    Process {
        id: wifi
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: qs.wifiOn = text.trim() === "enabled"
        }
    }

    Process {
        id: bluetooth
        command: ["bluetoothctl", "show"]
        stdout: StdioCollector {
            onStreamFinished: qs.btOn = text.includes("Powered: yes")
        }
    }

    Process {
        id: audio
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/Volume:\s*([\d.]+)/);
                if (match) qs.volume = Math.min(1, Number(match[1]));
                qs.mutedAudio = text.includes("MUTED");
            }
        }
    }

    Process {
        id: light
        command: ["brightnessctl", "-c", "backlight", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/(\d+)%/);
                qs.hasBacklight = match !== null;
                if (match) qs.brightness = Number(match[1]) / 100;
            }
        }
    }

    Timer {
        interval: 3000
        running: qs.visible
        repeat: true
        onTriggered: qs.refresh()
    }

    // ===== Popup =====
    Rectangle {
        anchors.fill: parent
        radius: qs.popupRadius
        color: qs.bg
        border.width: qs.popupBorderWidth
        border.color: qs.line

        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 12
            visible: !qs.confirming

            // Header
            RowLayout {
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: "Quick Settings"
                    color: qs.fg
                    font.family: qs.uiFont
                    font.pixelSize: qs.fontSize + 2
                    font.weight: Font.DemiBold
                }

                // Bar settings icon
                Text {
                    text: "󰒓"
                    color: qs.fg
                    font.family: qs.iconFont
                    font.pixelSize: qs.iconSize - 2

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: qs.bar.openBarSettings()
                    }
                }

                Text {
                    text: "󰅖"
                    color: qs.muted
                    font.family: qs.iconFont
                    font.pixelSize: qs.iconSize - 2

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: qs.closePopup()
                    }
                }
            }

            // Wi-Fi and Bluetooth
            RowLayout {
                spacing: 10

                ToggleCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 150
                    Layout.preferredHeight: qs.buttonHeight
                    symbol: qs.wifiOn ? "󰖩" : "󰖪"
                    label: "Wi-Fi"
                    checked: qs.wifiOn
                    activeColor: qs.active
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.fg
                    onToggled: qs.toggleWifi()
                }

                ToggleCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 150
                    Layout.preferredHeight: qs.buttonHeight
                    symbol: qs.btOn ? "󰂯" : "󰂲"
                    label: "Bluetooth"
                    checked: qs.btOn
                    activeColor: qs.active
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.fg
                    onToggled: qs.toggleBluetooth()
                }
            }

            // Sound
            RowLayout {
                Text {
                    Layout.fillWidth: true
                    text: "Sound"
                    color: qs.muted
                    font.family: qs.uiFont
                    font.pixelSize: qs.fontSize
                }
                Text {
                    text: qs.mutedAudio ? "Muted" : Math.round(qs.volume * 100) + "%"
                    color: qs.fg
                    font.family: qs.uiFont
                    font.pixelSize: qs.fontSize
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 23
                color: qs.surface

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    Text {
                        text: qs.mutedAudio ? "󰖁" : "󰕾"
                        color: qs.fg
                        font.family: qs.iconFont
                        font.pixelSize: qs.iconSize - 2

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: qs.toggleMute()
                        }
                    }

                    SliderBar {
                        Layout.fillWidth: true
                        value: qs.mutedAudio ? 0 : qs.volume
                        activeColor: qs.active
                        trackColor: qs.line
                        onMoved: function(v) { qs.setVolume(v) }
                    }
                }
            }

            // Brightness
            RowLayout {
                visible: qs.hasBacklight

                Text {
                    Layout.fillWidth: true
                    text: "Brightness"
                    color: qs.muted
                    font.family: qs.uiFont
                    font.pixelSize: qs.fontSize
                }
                Text {
                    text: Math.round(qs.brightness * 100) + "%"
                    color: qs.fg
                    font.family: qs.uiFont
                    font.pixelSize: qs.fontSize
                }
            }

            Rectangle {
                visible: qs.hasBacklight
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 23
                color: qs.surface

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    Text {
                        text: "󰃠"
                        color: qs.fg
                        font.family: qs.iconFont
                        font.pixelSize: qs.iconSize - 2
                    }

                    SliderBar {
                        Layout.fillWidth: true
                        value: qs.brightness
                        activeColor: qs.active
                        trackColor: qs.line
                        onMoved: function(v) { qs.setBrightness(v) }
                    }
                }
            }

            // Bar settings button
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: qs.buttonRadius
                color: settingsMouse.containsMouse ? qs.hover : qs.surface

                Row {
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰒓"
                        color: qs.fg
                        font.family: qs.iconFont
                        font.pixelSize: qs.iconSize - 2
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Bar settings"
                        color: qs.fg
                        font.family: qs.uiFont
                        font.pixelSize: qs.fontSize
                    }
                }

                MouseArea {
                    id: settingsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: qs.bar.openBarSettings()
                }
            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: qs.line
            }

            // Power actions
            RowLayout {
                spacing: 8

                PowerButton {
                    symbol: "󰌾"
                    label: "Lock"
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.fg
                    onTriggered: {
                        qs.closePopup();
                        qs.run(["qs", "-c", "raix-lock"]);
                    }
                }
                PowerButton {
                    symbol: "󰍃"
                    label: "Logout"
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.fg
                    onTriggered: qs.powerAction("Logout", "󰍃", ["hyprctl", "dispatch", "exit"])
                }
                PowerButton {
                    symbol: "󰜉"
                    label: "Restart"
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.fg
                    onTriggered: qs.powerAction("Restart", "󰜉", ["systemctl", "reboot"])
                }
                PowerButton {
                    symbol: "󰐥"
                    label: "Power"
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.danger
                    onTriggered: qs.powerAction("Shutdown", "󰐥", ["systemctl", "poweroff"])
                }
            }
        }

        // Confirmation
        ColumnLayout {
            id: confirmBox
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 12
            visible: qs.confirming

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: qs.confirmIcon
                color: qs.danger
                font.family: qs.iconFont
                font.pixelSize: qs.iconSize + 8
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: qs.confirmTitle + "?"
                color: qs.fg
                font.family: qs.uiFont
                font.pixelSize: qs.fontSize + 5
                font.weight: Font.DemiBold
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Are you sure?"
                color: qs.muted
                font.family: qs.uiFont
                font.pixelSize: qs.fontSize
            }

            RowLayout {
                spacing: 8

                PowerButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: qs.buttonHeight
                    label: "Cancel"
                    surfaceColor: qs.surface
                    hoverColor: qs.hover
                    textColor: qs.fg
                    onTriggered: qs.confirming = false
                }
                PowerButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: qs.buttonHeight
                    label: "Confirm"
                    surfaceColor: qs.danger
                    hoverColor: "#ffaaaa"
                    textColor: "#1a1a1a"
                    onTriggered: qs.executePower()
                }
            }
        }
    }
}
