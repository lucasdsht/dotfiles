pragma ComponentBehavior: Bound

import Quickshell.Networking
import QtQuick
import QtQuick.Layouts
import "../../theme"

// Full-width password prompt for a Wi-Fi network. The dashboard swaps to this
// when a secured network is picked, so the pill morphs into it.
// Enter connects, Esc goes back. Stays open (with the error) if it fails, and
// closes itself once the network is connected.
Item {
    id: root

    property var network: null

    signal back()

    implicitWidth: 420
    implicitHeight: layout.implicitHeight + 40

    property bool reveal: false
    property bool connecting: false
    property string error: ""

    function reset() {
        input.text = ""
        root.reveal = false
        root.connecting = false
        root.error = ""
        input.forceActiveFocus()
    }

    function connect() {
        if (!root.network || input.text.length === 0 || root.connecting) return
        root.error = ""
        root.connecting = true
        root.network.connectWithPsk(input.text)
    }

    onNetworkChanged: if (network) reset()

    Connections {
        target: root.network
        function onConnectionFailed(reason) {
            root.connecting = false
            root.error = reason === ConnectionFailReason.NoSecrets
                      || reason === ConnectionFailReason.WifiClientFailed
                      || reason === ConnectionFailReason.WifiAuthTimeout
                ? "Wrong password, try again"
                : "Couldn't connect (" + ConnectionFailReason.toString(reason) + ")"
            input.selectAll()
            input.forceActiveFocus()
        }
        function onConnectedChanged() {
            if (root.network && root.network.connected) {
                root.connecting = false
                root.back()
            }
        }
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 20
        spacing: 16

        // title
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 20
                color: backArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                Text {
                    anchors.centerIn: parent
                    text: Icons.back
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 18
                }
                MouseArea {
                    id: backArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.back()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: "Connect to"
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.network ? root.network.name : ""
                    elide: Text.ElideRight
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                    font.bold: true
                }
            }

            Text {
                text: Icons.wifi
                color: Colors.accent
                font.family: Colors.fontFamily
                font.pixelSize: 22
            }
        }

        // password field
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            radius: 26
            color: Colors.surface
            border.width: 2
            border.color: root.error !== "" ? Colors.danger
                        : input.activeFocus ? Colors.accent : "transparent"
            Behavior on border.color { ColorAnimation { duration: 150 } }

            Text {
                id: lockIcon
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.lock
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 16
            }

            TextInput {
                id: input
                anchors.left: lockIcon.right
                anchors.leftMargin: 12
                anchors.right: eye.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.text
                selectionColor: Colors.accent
                selectedTextColor: Colors.background
                font.family: Colors.fontFamily
                font.pixelSize: 16
                font.letterSpacing: root.reveal ? 0 : 2
                echoMode: root.reveal ? TextInput.Normal : TextInput.Password
                passwordCharacter: "•"
                clip: true
                enabled: !root.connecting

                Keys.onReturnPressed: root.connect()
                Keys.onEnterPressed: root.connect()
                Keys.onEscapePressed: root.back()
                onTextChanged: root.error = ""

                Text {
                    visible: input.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Password"
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                }
            }

            // show / hide
            Rectangle {
                id: eye
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 18
                color: eyeArea.containsMouse ? Colors.surfaceAlt : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: root.reveal ? Icons.eyeOff : Icons.eye
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 17
                }
                MouseArea {
                    id: eyeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.reveal = !root.reveal; input.forceActiveFocus() }
                }
            }
        }

        // status
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            visible: text !== ""
            text: root.connecting ? "Connecting…" : root.error
            color: root.error !== "" ? Colors.danger : Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
        }

        // buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredWidth: cancelLabel.implicitWidth + 36
                Layout.preferredHeight: 40
                radius: 20
                color: cancelArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                Text {
                    id: cancelLabel
                    anchors.centerIn: parent
                    text: "Cancel"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                }
                MouseArea {
                    id: cancelArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.back()
                }
            }

            Rectangle {
                readonly property bool ready: input.text.length > 0 && !root.connecting
                Layout.preferredWidth: connectLabel.implicitWidth + 40
                Layout.preferredHeight: 40
                radius: 20
                color: ready ? Colors.accent : Qt.alpha(Colors.accent, 0.35)
                Behavior on color { ColorAnimation { duration: 150 } }
                Text {
                    id: connectLabel
                    anchors.centerIn: parent
                    text: root.connecting ? "Connecting…" : "Connect"
                    color: Colors.background
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: parent.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.connect()
                }
            }
        }
    }
}
