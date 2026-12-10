pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../theme"

// Notification popups (top-right toasts) + a persistent history the
// Dashboard reads from. Registers as the system's org.freedesktop.Notifications
// daemon -- don't run dunst/mako/etc alongside this.
PanelWindow {
    id: root
    color: "transparent"
    visible: activePopups.length > 0

    anchors {
        top: true
        right: true
    }
    margins.top: 10
    margins.right: 10

    implicitWidth: 320
    implicitHeight: popupColumn.implicitHeight

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell:notifications"

    property bool doNotDisturb: false
    property var activePopups: []

    readonly property alias trackedNotifications: server.trackedNotifications

    function toggleDnd() { root.doNotDisturb = !root.doNotDisturb }

    function dismissPopup(notification) {
        root.activePopups = root.activePopups.filter(n => n !== notification)
    }

    function clearAll() {
        const list = server.trackedNotifications.values.slice()
        for (const n of list) n.dismiss()
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: (notification) => {
            notification.tracked = true

            if (!root.doNotDisturb) {
                root.activePopups = [...root.activePopups, notification]
            }

            notification.closed.connect(() => root.dismissPopup(notification))
        }
    }

    ColumnLayout {
        id: popupColumn
        anchors.right: parent.right
        anchors.top: parent.top
        width: 320
        spacing: 8

        Repeater {
            model: root.activePopups

            delegate: Rectangle {
                id: toast
                required property var modelData

                Layout.fillWidth: true
                Layout.preferredHeight: contentColumn.implicitHeight + 24
                radius: Colors.radius
                color: Colors.surface
                border.color: toast.modelData.urgency === NotificationUrgency.Critical ? Colors.danger : Colors.border
                border.width: Colors.borderWidth

                Timer {
                    // spec: -1 = default timeout, 0 = never expire, >0 = ms
                    interval: toast.modelData.expireTimeout > 0 ? toast.modelData.expireTimeout : 5000
                    running: toast.modelData.expireTimeout !== 0
                    onTriggered: root.dismissPopup(toast.modelData)
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.dismissPopup(toast.modelData)
                }

                ColumnLayout {
                    id: contentColumn
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Image {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            source: toast.modelData.image.length > 0
                                ? toast.modelData.image
                                : Quickshell.iconPath(toast.modelData.appIcon, "")
                            fillMode: Image.PreserveAspectFit
                            visible: source != ""
                        }

                        Text {
                            Layout.fillWidth: true
                            text: toast.modelData.summary
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "✕"
                            color: Colors.textMuted
                            font.pixelSize: 13

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                onClicked: root.dismissPopup(toast.modelData)
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: toast.modelData.body
                        visible: text.length > 0
                        textFormat: Text.StyledText
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: toast.modelData.actions.length > 0

                        Repeater {
                            model: toast.modelData.actions

                            delegate: Rectangle {
                                id: actionButton
                                required property var modelData

                                Layout.preferredHeight: 26
                                Layout.preferredWidth: actionLabel.implicitWidth + 16
                                radius: Colors.radiusSmall
                                color: Colors.surfaceAlt
                                border.color: Colors.border
                                border.width: Colors.borderWidth

                                Text {
                                    id: actionLabel
                                    anchors.centerIn: parent
                                    text: actionButton.modelData.text
                                    color: Colors.text
                                    font.family: Colors.fontFamily
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        actionButton.modelData.invoke()
                                        root.dismissPopup(toast.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
