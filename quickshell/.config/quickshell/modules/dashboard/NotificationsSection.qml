pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"

ColumnLayout {
    id: root

    property var notifications: null

    Layout.fillWidth: true
    spacing: 16

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: "Notifications"
            color: Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 14
            font.bold: true
        }

        Item { Layout.fillWidth: true } // spacer

        Rectangle {
            visible: root.notifications && root.notifications.trackedNotifications.values.length > 0
            Layout.preferredWidth: clearLabel.implicitWidth + 20
            Layout.preferredHeight: 26
            radius: height / 2
            color: clearAllArea.containsMouse ? Colors.surfaceAlt : Colors.background
            border.color: Colors.border
            border.width: Colors.borderWidth

            Text {
                id: clearLabel
                anchors.centerIn: parent
                text: "Clear"
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 11
            }

            MouseArea {
                id: clearAllArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.notifications && root.notifications.clearAll()
            }
        }
    }

    ListView {
        id: notificationsList
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        model: root.notifications ? root.notifications.trackedNotifications.values.slice().reverse() : []

        Text {
            anchors.centerIn: parent
            visible: notificationsList.count === 0
            text: "No notifications"
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
        }

        delegate: Rectangle {
            id: notifRow
            required property var modelData

            width: notificationsList.width
            height: 64
            radius: Colors.radius
            color: Colors.background

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: Colors.radiusSmall
                    color: Colors.surfaceAlt

                    Image {
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        source: notifRow.modelData.image.length > 0
                            ? notifRow.modelData.image
                            : Quickshell.iconPath(notifRow.modelData.appIcon, "")
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: notifRow.modelData.summary
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: notifRow.modelData.body.length > 0
                            ? notifRow.modelData.body
                            : notifRow.modelData.appName
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Text {
                    text: "✕"
                    color: Colors.textMuted
                    font.pixelSize: 12

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        onClicked: notifRow.modelData.dismiss()
                    }
                }
            }
        }
    }
}
