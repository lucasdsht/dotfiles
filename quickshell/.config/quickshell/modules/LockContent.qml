pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../theme"
import "pill"

// What the lock screen shows (one per screen): the wallpaper blurred and
// dimmed, a big clock and the date, your avatar and name, a pill-shaped
// password field, and at the bottom what's playing and the battery.
// LockScreen.qml owns the state and PAM; this is only the look.
Item {
    id: root

    property string wallpaper: ""          // file path; plain color when empty
    property string errorText: ""
    property bool authenticating: false
    property bool focusInput: true
    signal submit(string password)

    // Notification history (the Notifications service), newest first. For
    // privacy only the app, title and time show: set showNotificationContent
    // to true to show the message text and pictures as well.
    property var notifications: null
    property bool showNotificationContent: false
    readonly property var history: notifications
        ? notifications.trackedNotifications.values.slice().reverse() : []
    readonly property int historyShown: 5

    // The panel shows for a few seconds after locking, a new notification
    // or moving the mouse, then slides away (it stays while hovered).
    property int notifSeconds: 6
    property bool notifVisible: true
    function revealNotifs() {
        root.notifVisible = true
        notifTimer.restart()
    }
    Timer {
        id: notifTimer
        interval: root.notifSeconds * 1000
        running: true
        onTriggered: if (!notifHover.hovered) root.notifVisible = false
    }
    onHistoryChanged: revealNotifs()

    // any mouse movement brings it back (doesn't take clicks or focus)
    HoverHandler {
        id: screenHover
        onPointChanged: root.revealNotifs()
    }

    readonly property string user: Quickshell.env("USER")
    readonly property string avatar: Quickshell.env("HOME") + "/Pictures/avatar.png"

    function clear() { input.text = "" }
    function shake() { shakeAnim.restart() }
    onErrorTextChanged: if (errorText !== "") { clear(); shake() }

    property date now: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    // ---- background ----
    Rectangle {
        anchors.fill: parent
        color: Colors.background
    }
    Image {
        id: wall
        anchors.fill: parent
        source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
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
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colors.background, 0.55)
    }

    // everything fades and rises in when the lock appears
    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: intro.start()
        ParallelAnimation {
            id: intro
            NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: 500; easing.type: Easing.OutCubic }
            NumberAnimation { target: clockCol; property: "anchors.verticalCenterOffset"; from: -150; to: -170; duration: 700; easing.type: Easing.OutCubic }
        }

        // ---- clock ----
        ColumnLayout {
            id: clockCol
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -170
            spacing: 0

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDate(root.now, "dddd d MMMM")
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 18
                font.weight: Font.Medium
                font.letterSpacing: 1
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatTime(root.now, "hh:mm")
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 112
                font.weight: Font.ExtraBold
                font.letterSpacing: -2
            }
        }

        // ---- who + password ----
        ColumnLayout {
            id: authCol
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.verticalCenter
            anchors.topMargin: 10
            spacing: 14

            // avatar with an accent ring, or the first letter
            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 84
                Layout.preferredHeight: 84

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: root.errorText !== "" ? Colors.danger : Colors.accent
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: width / 2
                    color: Colors.surfaceAlt
                    visible: avatarImg.status !== Image.Ready
                    Text {
                        anchors.centerIn: parent
                        text: root.user.charAt(0).toUpperCase()
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 30
                        font.weight: Font.ExtraBold
                    }
                }
                Image {
                    id: avatarImg
                    anchors.fill: parent
                    anchors.margins: 5
                    source: "file://" + root.avatar
                    sourceSize.width: 160
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }
                Rectangle { id: avatarMask; anchors.fill: avatarImg; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: avatarImg
                    source: avatarImg
                    visible: avatarImg.status === Image.Ready
                    maskEnabled: true
                    maskSource: avatarMask
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.user
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 15
                font.weight: Font.Bold
            }

            // the password pill
            Rectangle {
                id: field
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 300
                Layout.preferredHeight: 48
                radius: 24
                color: Qt.alpha(Colors.surface, 0.85)
                border.width: input.activeFocus || root.errorText !== "" ? 1.5 : 1
                border.color: root.errorText !== "" ? Colors.danger
                            : input.activeFocus ? Qt.alpha(Colors.accent, 0.8) : Qt.alpha(Colors.text, 0.08)
                Behavior on border.color { ColorAnimation { duration: 150 } }

                transform: Translate { id: shakeX; x: 0 }
                SequentialAnimation {
                    id: shakeAnim
                    loops: 1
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
                    text: Icons.lock
                    color: input.activeFocus ? Colors.accent : Colors.textMuted
                    font.family: Colors.fontFamily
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
                    color: Colors.text
                    selectionColor: Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                    font.letterSpacing: 2
                    enabled: !root.authenticating
                    clip: true
                    focus: root.focusInput
                    onAccepted: if (text.length > 0) root.submit(text)

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text.length === 0
                        text: root.authenticating ? "Checking…" : "Password"
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }
                }

                // submit
                Rectangle {
                    id: goBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: input.text.length > 0 ? Colors.accent : Qt.alpha(Colors.text, 0.06)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Text {
                        anchors.centerIn: parent
                        text: root.authenticating ? Icons.dots : Icons.arrowRight
                        color: input.text.length > 0 ? Colors.background : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 16
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (input.text.length > 0) root.submit(input.text)
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 16
                text: root.errorText
                opacity: root.errorText !== "" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                color: Colors.danger
                font.family: Colors.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }

        // ---- right: notification history ----
        ColumnLayout {
            id: notifCol
            visible: root.history.length > 0 && root.width >= 1100 && opacity > 0
            anchors.right: parent.right
            anchors.rightMargin: root.notifVisible ? 48 : 8
            opacity: root.notifVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
            Behavior on anchors.rightMargin { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

            // hovering keeps it up; leaving restarts the countdown
            HoverHandler {
                id: notifHover
                onHoveredChanged: if (!hovered) notifTimer.restart()
            }
            anchors.verticalCenter: parent.verticalCenter
            width: 340
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.bottomMargin: 2
                spacing: 8
                Text {
                    text: Icons.bell
                    color: Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 15
                }
                Text {
                    text: "Notifications"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.ExtraBold
                }
                Rectangle {
                    implicitWidth: countText.implicitWidth + 14
                    implicitHeight: 20
                    radius: 10
                    color: Qt.alpha(Colors.accent, 0.2)
                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: root.history.length
                        color: Colors.accent
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.ExtraBold
                    }
                }
                Item { Layout.fillWidth: true }
            }

            Repeater {
                model: root.history.slice(0, root.historyShown)
                delegate: Rectangle {
                    id: notifItem
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: card.implicitHeight + 24
                    radius: 18
                    color: Qt.alpha(Colors.surface, 0.75)
                    // older ones fade a little
                    opacity: 1 - notifItem.index * 0.08

                    NotifCard {
                        id: card
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 12
                        notification: notifItem.modelData
                        arrived: root.notifications.arrivedAt(notifItem.modelData)
                        interactive: false
                        showActions: false
                        showContent: root.showNotificationContent
                        bodyLines: 2
                    }
                }
            }

            Text {
                Layout.leftMargin: 6
                visible: root.history.length > root.historyShown
                text: "+" + (root.history.length - root.historyShown) + " more"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        // ---- bottom: now playing + battery ----
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 36
            visible: Media.hasPlayer || Status.hasBattery
            width: bottomRow.implicitWidth + 24
            height: 40
            radius: 20
            color: Qt.alpha(Colors.surface, 0.75)

            Row {
                id: bottomRow
                anchors.centerIn: parent
                spacing: 14

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Media.hasPlayer
                    spacing: 10
                    MediaBars {
                        anchors.verticalCenter: parent.verticalCenter
                        playing: Media.playing
                        barHeight: 12
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Media.title
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        width: Math.min(implicitWidth, 220)
                        elide: Text.ElideRight
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Media.artist !== ""
                        text: Media.artist
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        width: Math.min(implicitWidth, 140)
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 28; radius: 14
                        color: playArea.containsMouse ? Qt.alpha(Colors.text, 0.12) : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: Media.playing ? Icons.pause : Icons.play
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 15
                        }
                        MouseArea {
                            id: playArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Media.toggle()
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Media.hasPlayer && Status.hasBattery
                    width: 1; height: 16
                    color: Qt.alpha(Colors.textMuted, 0.3)
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Status.hasBattery
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Status.batteryIcon
                        color: Status.batteryLevel < 0.2 && !Status.charging ? Colors.danger : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 14
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(Status.batteryLevel * 100) + "%"
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
