pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../theme"

// Notification history inside the pill, newest first, with do-not-disturb
// and clear-all. Esc closes it.
Item {
    id: root

    required property var notifications

    signal done()

    readonly property int maxListHeight: 420
    readonly property var items: root.notifications.trackedNotifications.values.slice().reverse()

    implicitWidth: 420
    implicitHeight: header.height + 28 + 12
                    + (root.items.length === 0 ? 72 : Math.min(list.contentHeight, root.maxListHeight))

    function reset() {
        root.notifications.markSeen()
        list.positionViewAtBeginning()
        keys.forceActiveFocus()
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: root.done()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        RowLayout {
            id: header
            Layout.fillWidth: true
            Layout.leftMargin: 4
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Notifications"
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 14
                font.bold: true
            }

            HeaderButton {
                icon: root.notifications.doNotDisturb ? Icons.bellOff : Icons.bell
                label: root.notifications.doNotDisturb ? "Silent" : "On"
                active: root.notifications.doNotDisturb
                onClicked: root.notifications.toggleDnd()
            }

            HeaderButton {
                visible: root.items.length > 0
                icon: Icons.clearAll
                label: "Clear"
                onClicked: root.notifications.clearAll()
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: root.items

            delegate: Rectangle {
                id: row
                required property var modelData
                width: list.width
                height: card.implicitHeight + 24
                radius: 16
                color: Colors.surface

                NotifCard {
                    id: card
                    anchors.fill: parent
                    anchors.margins: 12
                    notification: row.modelData
                    arrived: root.notifications.arrivedAt(row.modelData)
                    bodyLines: 2
                    onActivated: { root.notifications.activate(row.modelData); root.done() }
                    onClosed: row.modelData.dismiss()
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.items.length === 0
                text: "All caught up"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
            }
        }
    }

    component HeaderButton: Rectangle {
        id: btn
        property string icon
        property string label
        property bool active: false
        signal clicked()

        implicitWidth: btnRow.implicitWidth + 20
        implicitHeight: 28
        radius: 14
        color: active ? Colors.accent : btnArea.containsMouse ? Colors.surfaceAlt : Colors.surface

        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                text: btn.icon
                color: btn.active ? Colors.background : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 13
            }
            Text {
                text: btn.label
                color: btn.active ? Colors.background : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 11
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
