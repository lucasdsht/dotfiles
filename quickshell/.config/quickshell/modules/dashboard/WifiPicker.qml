pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../../components"
import "../../theme"

ColumnLayout {
    id: root

    property var wifiState: null

    Layout.fillWidth: true
    visible: root.wifiState !== null && root.wifiState.listOpen
    spacing: 8

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: "Wi-Fi"
            color: Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 13
            font.bold: true
        }

        Item { Layout.fillWidth: true } // spacer

        Tile {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 26
            label: Networking.wifiEnabled ? "On" : "Off"
            active: Networking.wifiEnabled
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        }
    }

    ListView {
        id: networksList
        Layout.fillWidth: true
        Layout.preferredHeight: 180
        clip: true
        spacing: 4
        visible: Networking.wifiEnabled
        model: root.wifiState ? root.wifiState.sortedNetworks : []

        Text {
            anchors.centerIn: parent
            visible: networksList.count === 0
            text: root.wifiState && root.wifiState.wifiDevice ? "No networks found" : "No Wi-Fi adapter found"
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
        }

        delegate: ColumnLayout {
            id: networkDelegateRoot
            required property var modelData

            property bool showPasswordField: modelData === root.wifiState.pendingPasswordNetwork
            property bool connectFailed: false

            width: networksList.width
            spacing: 4

            Connections {
                target: networkDelegateRoot.modelData
                function onConnectionFailed(reason) {
                    networkDelegateRoot.connectFailed = true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: Colors.radiusSmall
                color: networkArea.containsMouse ? Colors.surfaceAlt : Colors.background

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: networkDelegateRoot.modelData.name
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.bold: networkDelegateRoot.modelData.connected
                        elide: Text.ElideRight
                    }

                    Text {
                        text: networkDelegateRoot.connectFailed
                            ? "Failed"
                            : networkDelegateRoot.modelData.connected
                                ? "Connected"
                                : networkDelegateRoot.modelData.stateChanging
                                    ? "Connecting…"
                                    : Math.round(networkDelegateRoot.modelData.signalStrength * 100) + "%"
                        color: networkDelegateRoot.connectFailed ? Colors.danger : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    id: networkArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        const net = networkDelegateRoot.modelData
                        networkDelegateRoot.connectFailed = false
                        if (net.connected) return
                        if (net.known || net.security === WifiSecurityType.Open) {
                            net.connect()
                        } else {
                            root.wifiState.pendingPasswordNetwork = net
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: networkDelegateRoot.showPasswordField
                spacing: 6

                TextInput {
                    id: passwordInput
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    leftPadding: 8
                    rightPadding: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    echoMode: TextInput.Password
                    clip: true

                    Keys.onReturnPressed: connectButton.confirm()
                    Keys.onEnterPressed: connectButton.confirm()
                    Keys.onEscapePressed: root.wifiState.pendingPasswordNetwork = null

                    Rectangle {
                        anchors.fill: parent
                        z: -1
                        radius: Colors.radiusSmall
                        color: Colors.background
                        border.color: Colors.border
                        border.width: Colors.borderWidth
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Password"
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        visible: passwordInput.text.length === 0
                    }

                    Component.onCompleted: forceActiveFocus()
                }

                Tile {
                    id: connectButton
                    Layout.preferredWidth: 60
                    Layout.preferredHeight: 30
                    label: "Connect"

                    function confirm() {
                        networkDelegateRoot.modelData.connectWithPsk(passwordInput.text)
                        root.wifiState.pendingPasswordNetwork = null
                    }

                    onClicked: confirm()
                }
            }
        }
    }
}
