import QtQuick
import "../../theme"

// Three little bars that bounce while music plays, and rest flat when paused.
Row {
    id: root

    property bool playing: false
    property color color: Colors.accent
    property int barHeight: 12

    spacing: 2
    height: barHeight

    Repeater {
        model: [0.55, 1.0, 0.75]   // peak height of each bar
        delegate: Rectangle {
            id: bar
            required property real modelData
            required property int index
            anchors.bottom: parent.bottom
            width: 3
            radius: 1.5
            color: root.color
            height: root.barHeight * 0.3

            SequentialAnimation on height {
                running: root.playing
                loops: Animation.Infinite
                PauseAnimation { duration: bar.index * 120 }
                NumberAnimation { to: root.barHeight * bar.modelData; duration: 320 + bar.index * 60; easing.type: Easing.InOutSine }
                NumberAnimation { to: root.barHeight * 0.3; duration: 320 + bar.index * 60; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) bar.height = root.barHeight * 0.3
            }
        }
    }
}
