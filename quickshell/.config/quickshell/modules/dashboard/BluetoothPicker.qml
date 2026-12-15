pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../theme"

ColumnLayout {
    id: root

    property var btState: null

    Layout.fillWidth: true
    visible: root.btState !== null && root.btState.listOpen
    spacing: 8

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: "Bluetooth"
            color: Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 13
            font.bold: true
        }

        Item { Layout.fillWidth: true } // spacer

        Tile {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 26
            label: root.btState && root.btState.btAdapter && root.btState.btAdapter.enabled ? "On" : "Off"
            active: root.btState && root.btState.btAdapter && root.btState.btAdapter.enabled
            onClicked: root.btState && root.btState.btAdapter && (root.btState.btAdapter.enabled = !root.btState.btAdapter.enabled)
        }
    }

    ListView {
        id: devicesList
        Layout.fillWidth: true
        Layout.preferredHeight: 180
        clip: true
        spacing: 4
        visible: root.btState && root.btState.btAdapter && root.btState.btAdapter.enabled
        model: root.btState ? root.btState.sortedDevices : []

        Text {
            anchors.centerIn: parent
            visible: devicesList.count === 0
            text: root.btState && root.btState.btAdapter ? "No devices found" : "No Bluetooth adapter found"
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
        }

        delegate: Rectangle {
            id: deviceRow
            required property var modelData

            width: devicesList.width
            height: 44
            radius: Colors.radiusSmall
            color: deviceArea.containsMouse ? Colors.surfaceAlt : Colors.background

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Image {
                    // only themed icons that exist (a missing one renders as a checkerboard)
                    readonly property string path: deviceRow.modelData.icon
                        ? Quickshell.iconPath(deviceRow.modelData.icon, true) : ""
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    visible: path !== ""
                    source: path
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Text {
                    Layout.fillWidth: true
                    text: deviceRow.modelData.name
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    font.bold: deviceRow.modelData.connected
                    elide: Text.ElideRight
                }

                Text {
                    text: deviceRow.modelData.connected
                        ? "Connected"
                        : deviceRow.modelData.pairing
                            ? "Pairing…"
                            : deviceRow.modelData.paired
                                ? "Paired"
                                : ""
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 10
                }
            }

            MouseArea {
                id: deviceArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    const dev = deviceRow.modelData
                    if (dev.connected) {
                        dev.disconnect()
                    } else if (dev.paired) {
                        dev.connect()
                    } else {
                        dev.pair()
                    }
                }
            }
        }
    }
}
