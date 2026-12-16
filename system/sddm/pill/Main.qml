// SDDM login theme matching the Quickshell lock screen: blurred wallpaper,
// big clock, avatar, a pill-shaped password field, session and power pills.
// Colors and background follow the shell theme (theme.conf.user and
// "background" are rewritten on every theme change; see install.sh).
//
// Test without logging out:
//   sddm-greeter-qt6 --test-mode --theme ~/dotfiles/system/sddm/pill

import QtQuick
import QtQuick.Effects

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: c.bg

    // ---- theme ----
    QtObject {
        id: c
        readonly property color bg:       config.bg || "#1e1e2e"
        readonly property color surface:  config.surface || "#313244"
        readonly property color text:     config.text || "#cdd6f4"
        readonly property color muted:    config.muted || "#a6adc8"
        readonly property color accent:   config.accent || "#cba6f7"
        readonly property color onAccent: config.onAccent || "#1e1e2e"
        readonly property color danger:   config.danger || "#f38ba8"
        readonly property string font:    config.font || "JetBrainsMono Nerd Font"
    }
    function glyph(cp) { return String.fromCodePoint(cp) }

    // ---- state ----
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property string userName: ""
    property string userRealName: ""
    property string userIcon: ""
    property string sessionName: ""
    property string errorText: ""
    property bool busy: false

    // read the chosen user / session out of the models
    Repeater {
        model: userModel
        delegate: Item {
            required property int index
            required property string name
            required property string realName
            required property string icon
            Component.onCompleted: update()
            function update() {
                if (index !== root.userIndex) return
                root.userName = name
                root.userRealName = realName
                root.userIcon = icon
            }
            Connections { target: root; function onUserIndexChanged() { update() } }
        }
    }
    Repeater {
        model: sessionModel
        delegate: Item {
            required property int index
            required property string name
            Component.onCompleted: update()
            function update() { if (index === root.sessionIndex) root.sessionName = name }
            Connections { target: root; function onSessionIndexChanged() { update() } }
        }
    }

    function login() {
        if (input.text.length === 0 || root.busy) return
        root.busy = true
        root.errorText = ""
        sddm.login(root.userName, input.text, root.sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.errorText = "Incorrect password"
            input.text = ""
            shake.restart()
            input.forceActiveFocus()
        }
        function onLoginSucceeded() { root.busy = false }
    }

    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    // ---- background ----
    Image {
        id: wall
        anchors.fill: parent
        source: config.background || ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        visible: wall.status === Image.Ready
        blurEnabled: true
        blurMax: 64
        blur: 1.0
        saturation: 0.1
    }
    Rectangle { anchors.fill: parent; color: Qt.alpha(c.bg, 0.55) }

    // ---- clock ----
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -170
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(root.now, "dddd d MMMM")
            color: c.muted
            font.family: c.font
            font.pixelSize: 18
            font.weight: Font.Medium
            font.letterSpacing: 1
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "hh:mm")
            color: c.text
            font.family: c.font
            font.pixelSize: 112
            font.weight: Font.ExtraBold
            font.letterSpacing: -2
        }
    }

    // ---- who + password ----
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.verticalCenter
        anchors.topMargin: 10
        spacing: 14

        // avatar (click to switch user when there are several)
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 84; height: 84

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: root.errorText !== "" ? c.danger : c.accent
                Behavior on border.color { ColorAnimation { duration: 200 } }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                radius: width / 2
                color: c.surface
                visible: avatar.status !== Image.Ready
                Text {
                    anchors.centerIn: parent
                    text: (root.userName || "?").charAt(0).toUpperCase()
                    color: c.text
                    font.family: c.font
                    font.pixelSize: 30
                    font.weight: Font.ExtraBold
                }
            }
            Image {
                id: avatar
                anchors.fill: parent
                anchors.margins: 5
                source: root.userIcon ? "file://" + root.userIcon : ""
                sourceSize.width: 160
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            Rectangle { id: avatarMask; anchors.fill: avatar; radius: width / 2; visible: false; layer.enabled: true }
            MultiEffect {
                anchors.fill: avatar
                source: avatar
                visible: avatar.status === Image.Ready
                maskEnabled: true
                maskSource: avatarMask
            }
            MouseArea {
                anchors.fill: parent
                enabled: userModel.count > 1
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.userIndex = (root.userIndex + 1) % userModel.count
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.userRealName || root.userName
            color: c.text
            font.family: c.font
            font.pixelSize: 15
            font.weight: Font.Bold
        }

        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 300; height: 48; radius: 24
            color: Qt.alpha(c.surface, 0.85)
            border.width: input.activeFocus || root.errorText !== "" ? 1.5 : 1
            border.color: root.errorText !== "" ? c.danger
                        : input.activeFocus ? Qt.alpha(c.accent, 0.8) : Qt.alpha(c.text, 0.08)
            Behavior on border.color { ColorAnimation { duration: 150 } }

            transform: Translate { id: shakeX }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeX; property: "x"; to: -12; duration: 50 }
                NumberAnimation { target: shakeX; property: "x"; to: 10; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: -6; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: 3; duration: 50 }
                NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 40 }
            }

            Text {
                id: lockIcon
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                text: root.glyph(0xF033E)
                color: input.activeFocus ? c.accent : c.muted
                font.family: c.font
                font.pixelSize: 16
            }

            TextInput {
                id: input
                anchors.left: lockIcon.right
                anchors.leftMargin: 12
                anchors.right: goBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: c.text
                selectionColor: c.accent
                font.family: c.font
                font.pixelSize: 16
                font.letterSpacing: 2
                enabled: !root.busy
                clip: true
                focus: true
                onAccepted: root.login()
                Keys.onEscapePressed: text = ""

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text.length === 0
                    text: root.busy ? "Logging in…" : keyboard.capsLock ? "Password (Caps Lock is on)" : "Password"
                    color: keyboard.capsLock && !root.busy ? c.danger : c.muted
                    font.family: c.font
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
            }

            Rectangle {
                id: goBtn
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 18
                color: input.text.length > 0 ? c.accent : Qt.alpha(c.text, 0.06)
                Behavior on color { ColorAnimation { duration: 150 } }
                Text {
                    anchors.centerIn: parent
                    text: root.glyph(root.busy ? 0xF01D8 : 0xF0054)
                    color: input.text.length > 0 ? c.onAccent : c.muted
                    font.family: c.font
                    font.pixelSize: 16
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 16
            text: root.errorText
            opacity: root.errorText !== "" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            color: c.danger
            font.family: c.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    // ---- bottom: session (click to change) | power ----
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        width: bottomRow.implicitWidth + 16
        height: 40
        radius: 20
        color: Qt.alpha(c.surface, 0.75)

        Row {
            id: bottomRow
            anchors.centerIn: parent
            spacing: 4

            PillButton {
                glyphCp: 0xF0379
                label: root.sessionName
                onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessionModel.count
            }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 16; color: Qt.alpha(c.muted, 0.3) }
            PillButton { visible: sddm.canSuspend; glyphCp: 0xF04B2; onClicked: sddm.suspend() }
            PillButton { visible: sddm.canReboot; glyphCp: 0xF0709; onClicked: sddm.reboot() }
            PillButton { visible: sddm.canPowerOff; glyphCp: 0xF0425; danger: true; onClicked: sddm.powerOff() }
        }
    }

    component PillButton: Rectangle {
        id: pb
        property int glyphCp
        property string label: ""
        property bool danger: false
        signal clicked()
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: label !== "" ? pbRow.implicitWidth + 20 : 32
        height: 32
        radius: 16
        color: pbArea.containsMouse ? Qt.alpha(pb.danger ? c.danger : c.text, pb.danger ? 0.18 : 0.1) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: pbRow
            anchors.centerIn: parent
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.glyph(pb.glyphCp)
                color: pbArea.containsMouse ? (pb.danger ? c.danger : c.accent) : c.text
                font.family: c.font
                font.pixelSize: 15
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: pb.label !== ""
                text: pb.label
                color: c.text
                font.family: c.font
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
        MouseArea {
            id: pbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pb.clicked()
        }
    }

    Component.onCompleted: input.forceActiveFocus()
}
