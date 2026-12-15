import QtQuick
import QtQuick.Layouts
import "../../theme"

RowLayout {
    id: root

    property var player: null
    property bool hasActiveMedia: false

    Layout.fillWidth: true
    spacing: 10
    visible: root.hasActiveMedia

    Rectangle {
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
        radius: Colors.radiusSmall
        color: Colors.surfaceAlt
        clip: true

        Image {
            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Text {
        Layout.fillWidth: true
        text: root.player ? root.player.trackTitle : ""
        color: Colors.text
        font.family: Colors.fontFamily
        font.pixelSize: 13
        elide: Text.ElideRight
    }

    Text {
        text: "🔀"
        color: root.player && root.player.shuffle ? Colors.accent : Colors.textMuted
        font.pixelSize: 13

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: root.player && (root.player.shuffle = !root.player.shuffle)
        }
    }

    Text {
        text: "⏮"
        color: Colors.text
        font.pixelSize: 14

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: root.player && root.player.previous()
        }
    }

    Text {
        text: root.player && root.player.isPlaying ? "⏸" : "▶"
        color: Colors.text
        font.pixelSize: 14

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: root.player && root.player.togglePlaying()
        }
    }

    Text {
        text: "⏭"
        color: Colors.text
        font.pixelSize: 14

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: root.player && root.player.next()
        }
    }
}
