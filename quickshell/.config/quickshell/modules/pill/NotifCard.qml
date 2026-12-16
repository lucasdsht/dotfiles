pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"

// One notification: icon, app name and age, summary, body, action buttons.
// Used for the toast and for each row of the history.
Item {
    id: root

    property var notification: null
    // Same fields with safe defaults, so an empty card doesn't throw
    readonly property var n: notification || ({
        appName: "", appIcon: "", image: "", summary: "", body: "", actions: [], urgency: 0
    })
    property int bodyLines: 3
    property bool showActions: true
    // The lock screen shows cards read-only and, by default, without their
    // content (message text and image previews), for privacy.
    property bool interactive: true
    property bool showContent: true

    signal activated()    // clicked the card
    signal closed()       // clicked the x

    readonly property bool critical: n.urgency === NotificationUrgency.Critical
    // An image or file path is used as is; an icon name only if the theme has it
    // (a missing themed icon renders as a magenta checkerboard otherwise).
    readonly property string iconSource: {
        const themed = name => name.length > 0 ? Quickshell.iconPath(name, true) : ""
        // the image is often content (a sender's avatar, a screenshot): only the
        // app's own icon when content is hidden
        for (const src of [root.showContent ? (root.n.image || "") : "", root.n.appIcon || ""]) {
            if (src.length === 0) continue
            // a picture file (screenshot, avatar) is content too
            if (!root.showContent && (src.startsWith("/") || src.startsWith("file:") || src.startsWith("image://icon//"))) continue
            if (src.startsWith("image://icon/")) {
                const found = themed(src.slice(13).split("?")[0])
                if (found) return found
            } else if (src.startsWith("/") || src.startsWith("file:") || src.startsWith("image:")) {
                return src
            } else {
                const found = themed(src)
                if (found) return found
            }
        }
        return ""
    }

    property date arrived: new Date()

    implicitHeight: layout.implicitHeight

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    RowLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 12

        // icon / image, or the app's first letter
        Rectangle {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            radius: 12
            color: Qt.alpha(root.critical ? Colors.danger : Colors.accent, 0.16)
            clip: true

            IconImage {
                anchors.centerIn: parent
                width: root.iconSource.startsWith("image://icon/") ? 22 : 38
                height: width
                visible: root.iconSource !== ""
                source: root.iconSource
                asynchronous: true
            }

            Text {
                anchors.centerIn: parent
                visible: root.iconSource === ""
                text: (root.n.appName || "?").charAt(0).toUpperCase()
                color: root.critical ? Colors.danger : Colors.accent
                font.family: Colors.fontFamily
                font.pixelSize: 14
                font.bold: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: root.n.appName || "Notification"
                    elide: Text.ElideRight
                    color: root.critical ? Colors.danger : Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    text: Qt.formatDateTime(root.arrived, "hh:mm")
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    visible: root.interactive
                    text: Icons.close
                    color: closeArea.containsMouse ? Colors.text : Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 14

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closed()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.n.summary
                elide: Text.ElideRight
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 13
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                visible: root.showContent && text.length > 0
                text: root.n.body
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: root.bodyLines
                elide: Text.ElideRight
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
            }

            // Wide pictures (screenshots) get a real preview; square ones
            // (album art, avatars) stay as the small icon.
            Item {
                id: preview
                // a picture file sent as the image or the app icon (notify-send -i /path.png)
                readonly property string src: {
                    for (let v of [root.n.image || "", root.n.appIcon || ""]) {
                        // Quickshell wraps file paths as image://icon//abs/path
                        if (v.startsWith("image://icon//")) v = v.slice(13)
                        if (v.startsWith("/") || v.startsWith("file:") || (v.startsWith("image:") && !v.startsWith("image://icon/")))
                            return v
                    }
                    return ""
                }
                readonly property bool wide: previewImage.status === Image.Ready
                    && previewImage.implicitWidth >= previewImage.implicitHeight * 1.25
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.preferredHeight: wide ? Math.min(150, width * previewImage.implicitHeight / previewImage.implicitWidth) : 0
                visible: wide && root.showContent

                Image {
                    id: previewImage
                    anchors.fill: parent
                    source: preview.src
                    sourceSize.width: 640
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Rectangle { id: previewMask; anchors.fill: parent; radius: 10; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: parent
                    source: previewImage
                    maskEnabled: true
                    maskSource: previewMask
                }
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                visible: root.showActions && root.interactive && actionRepeater.count > 0

                Repeater {
                    id: actionRepeater
                    // the "default" action is what clicking the card does
                    model: root.n.actions.filter(a => a.identifier !== "default")

                    delegate: Rectangle {
                        id: action
                        required property var modelData
                        width: actionLabel.implicitWidth + 20
                        height: 26
                        radius: 13
                        color: actionArea.containsMouse ? Colors.accent : Colors.surface

                        Text {
                            id: actionLabel
                            anchors.centerIn: parent
                            text: action.modelData.text
                            color: actionArea.containsMouse ? Colors.background : Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 11
                        }

                        MouseArea {
                            id: actionArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: action.modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
