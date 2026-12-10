import QtQuick
import QtQuick.Shapes
import "../theme"

// Icon centered in a circular progress ring, used for CPU/RAM/Disk usage.
Item {
    id: root

    property real value: 0    // 0-100
    property string icon: ""
    property int size: 52
    property int strokeWidth: 4

    implicitWidth: size
    implicitHeight: size

    Shape {
        anchors.fill: parent

        ShapePath {
            strokeColor: Colors.surfaceAlt
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: (root.size - root.strokeWidth) / 2
                radiusY: (root.size - root.strokeWidth) / 2
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: Colors.accent
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: (root.size - root.strokeWidth) / 2
                radiusY: (root.size - root.strokeWidth) / 2
                startAngle: -90
                sweepAngle: (root.value / 100) * 360
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: root.icon
        color: Colors.text
        font.family: Colors.fontFamily
        font.pixelSize: root.size * 0.32
    }
}
