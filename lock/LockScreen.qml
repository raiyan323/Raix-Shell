import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell

Rectangle {
    id: screen

    property string statusMessage: ""
    property bool authError: false
    property bool authenticating: false
    property bool blocked: false
    property int failures: 0
    signal authenticate(string password)

    readonly property string fontName: "Noto Sans"
    readonly property color ink: "#F5F5FF"
    readonly property color muted: "#B9BED5"
    readonly property color accent: "#B3A5FF"
    readonly property color surface: "#D9101425"
    readonly property color hover: "#343957"
    readonly property color outline: "#667F87B0"
    readonly property color danger: "#FFAAAA"
    readonly property string user: Quickshell.env("USER") || "user"
    readonly property string assets: "file://" + Quickshell.shellDir + "/assets/"

    // Power confirmation
    property bool confirming: false
    property string pendingName: ""
    property var pendingCommand: []

    color: "#101321"

    function submit() {
        if (authenticating || blocked || password.text.length === 0)
            return
        const value = password.text
        password.clear()
        authenticate(value)
    }

    function cancel() {
        confirming = false
        password.forceActiveFocus()
    }

    onFailuresChanged: shake.restart()

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Image {
        anchors.fill: parent
        source: screen.assets + "wallpaper.png"
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: "#18000000" }
    MouseArea { anchors.fill: parent; onClicked: password.forceActiveFocus() }

    // CLOCK
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: screen.height * 0.065

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 90
            font.weight: Font.Light
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            font.pixelSize: 21
            font.weight: Font.Light
        }
    }

    // UNLOCK AREA
    Column {
        width: 320
        spacing: 14
        anchors.horizontalCenter: parent.horizontalCenter
        y: screen.height * 0.29

        Item {
            width: 150
            height: 150
            anchors.horizontalCenter: parent.horizontalCenter

            Rectangle { anchors.fill: parent; anchors.margins: -5; radius: width / 2; color: "#25B3A5FF" }
            Rectangle { anchors.fill: parent; anchors.margins: -2; radius: width / 2; color: screen.accent }

            Item {
                anchors.fill: parent
                anchors.margins: 2

                Rectangle {
                    id: mask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }
                Image {
                    id: avatar
                    anchors.fill: parent
                    source: screen.assets + "avatar.png"
                    fillMode: Image.PreserveAspectCrop
                    mipmap: true
                    visible: false
                }
                MultiEffect {
                    anchors.fill: parent
                    source: avatar
                    maskEnabled: true
                    maskSource: mask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: screen.user
            font.pixelSize: 32
            font.weight: Font.Medium
        }

        Rectangle {
            width: parent.width
            height: 46
            radius: 23
            color: screen.surface
            border.color: screen.authError ? screen.danger
                : password.activeFocus ? screen.accent : screen.outline
            transform: Translate { id: shift }

            SequentialAnimation {
                id: shake
                NumberAnimation { target: shift; property: "x"; to: -10; duration: 50 }
                NumberAnimation { target: shift; property: "x"; to: 9; duration: 70 }
                NumberAnimation { target: shift; property: "x"; to: 0; duration: 60 }
            }

            TextInput {
                id: password
                anchors.fill: parent
                anchors.leftMargin: 17
                anchors.rightMargin: 48
                verticalAlignment: TextInput.AlignVCenter
                color: screen.ink
                selectionColor: screen.accent
                font.family: screen.fontName
                font.pixelSize: 15
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                clip: true
                focus: true
                readOnly: screen.authenticating || screen.blocked
                onAccepted: screen.submit()
                Keys.onEscapePressed: clear()
                Component.onCompleted: forceActiveFocus()

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: password.text.length === 0
                    text: "Password"
                    color: screen.muted
                    font.pixelSize: 15
                }
            }

            Rectangle {
                width: 36
                height: 36
                radius: 18
                anchors.right: parent.right
                anchors.rightMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                color: go.containsMouse ? "#66718BC4" : "#334C587F"

                Label {
                    anchors.centerIn: parent
                    text: screen.authenticating ? "…" : "→"
                    font.pixelSize: 24
                }
                MouseArea {
                    id: go
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: screen.submit()
                }
            }
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: screen.statusMessage
            color: screen.authError ? screen.danger : screen.muted
            font.pixelSize: 14
        }
    }

    // POWER BUTTONS
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 26
        anchors.bottomMargin: 22
        spacing: 5

        PowerButton {
            name: "Sleep"
            needsConfirm: false
            command: ["systemctl", "suspend"]
            icon: "M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"
        }
        PowerButton {
            name: "Restart"
            command: ["systemctl", "reboot"]
            icon: "M3 12a9 9 0 1 0 3-6.7L3 8 M3 3v5h5"
        }
        PowerButton {
            name: "Power off"
            command: ["systemctl", "poweroff"]
            icon: "M12 2v10 M18.4 6.6a9 9 0 1 1-12.8 0"
        }
    }

    // SLIDING CONFIRMATION
    Item {
        anchors.fill: parent
        opacity: screen.confirming ? 1 : 0
        visible: screen.confirming || opacity > 0
        enabled: screen.confirming
        Behavior on opacity { NumberAnimation { duration: 160 } }

        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: screen.cancel() }

        Rectangle {
            width: 260
            height: 108
            radius: 12
            anchors.right: parent.right
            anchors.rightMargin: 26
            anchors.bottom: parent.bottom
            anchors.bottomMargin: screen.confirming ? 70 : 44
            color: "#F0151A2B"
            border.color: screen.outline
            Behavior on anchors.bottomMargin {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            Label {
                y: 16
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: screen.pendingName + " the computer?"
                font.pixelSize: 15
                font.weight: Font.Medium
            }

            Row {
                y: 56
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10

                DialogButton {
                    id: cancelButton
                    text: "Cancel"
                    other: confirmButton
                    onActivated: screen.cancel()
                }
                DialogButton {
                    id: confirmButton
                    text: screen.pendingName
                    primary: true
                    other: cancelButton
                    onActivated: {
                        const command = screen.pendingCommand
                        screen.cancel()
                        Quickshell.execDetached(command)
                    }
                }
            }
        }
    }

    component Label: Text {
        color: screen.ink
        font.family: screen.fontName
    }

    component DialogButton: Rectangle {
        id: choice
        property string text
        property bool primary: false
        property Item other
        signal activated()

        width: 112
        height: 34
        radius: 17
        color: primary ? (choiceMouse.containsMouse ? "#D2C9FF" : screen.accent)
                       : (choiceMouse.containsMouse ? screen.hover : "transparent")
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? screen.ink : screen.outline

        KeyNavigation.tab: other
        KeyNavigation.backtab: other
        KeyNavigation.left: other
        KeyNavigation.right: other
        Keys.onReturnPressed: activated()
        Keys.onEnterPressed: activated()
        Keys.onSpacePressed: activated()
        Keys.onEscapePressed: screen.cancel()

        Label {
            anchors.centerIn: parent
            text: choice.text
            color: choice.primary ? "#17172A" : screen.ink
            font.pixelSize: 13
            font.weight: Font.Medium
        }
        MouseArea {
            id: choiceMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: choice.activated()
        }
    }

    component PowerButton: Rectangle {
        id: button
        property string name
        property string icon
        property var command
        property bool needsConfirm: true

        width: content.implicitWidth + 22
        height: 40
        radius: 9
        color: powerMouse.containsMouse
            || (screen.confirming && screen.pendingName === name)
            ? "#554B527D" : "transparent"

        Row {
            id: content
            anchors.centerIn: parent
            spacing: 7

            Item {
                width: 18
                height: 18

                Shape {
                    width: 24
                    height: 24
                    anchors.centerIn: parent
                    scale: 0.75
                    layer.enabled: true
                    layer.samples: 4

                    ShapePath {
                        strokeColor: powerMouse.containsMouse ? screen.accent : screen.ink
                        strokeWidth: 2.2
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: button.icon }
                    }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: button.name
                font.pixelSize: 12
            }
        }

        MouseArea {
            id: powerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!button.needsConfirm) {
                    Quickshell.execDetached(button.command)
                    return
                }
                screen.pendingName = button.name
                screen.pendingCommand = button.command
                screen.confirming = true
                Qt.callLater(() => cancelButton.forceActiveFocus())
            }
        }
    }
}
