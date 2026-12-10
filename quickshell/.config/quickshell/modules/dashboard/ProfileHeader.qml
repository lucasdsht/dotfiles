import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"

RowLayout {
    id: root

    property string uptimeText: "—"

    Layout.fillWidth: true
    spacing: 12

    Item {
        Layout.preferredWidth: 56
        Layout.preferredHeight: 56

        Image {
            id: avatarImage
            anchors.fill: parent
            source: "file://" + Quickshell.env("HOME") + "/Pictures/avatar.png"
            fillMode: Image.PreserveAspectCrop
            visible: true
            smooth: true
        }

        Rectangle {
            id: avatarMask
            anchors.fill: parent
            radius: width / 2
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: avatarImage
            maskEnabled: true
            maskSource: avatarMask
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Text {
            text: Quickshell.env("USER") || "User"
            color: Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 18
            font.bold: true
        }

        Text {
            text: "Uptime: " + root.uptimeText
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 11
        }
    }
}
