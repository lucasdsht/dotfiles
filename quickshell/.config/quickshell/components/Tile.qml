import QtQuick
import "../theme"

// Hoverable rounded rectangle + centered label + click, used for
// buttons in the Wallpaper panel and the Wi-Fi/Bluetooth pickers.
Rectangle {
    id: root

    property string label: ""
    property bool active: false
    property bool danger: false
    property color idleColor: Colors.background

    signal clicked()

    implicitHeight: 46
    radius: Colors.radiusSmall
    color: active ? Colors.accent
         : mouseArea.containsMouse ? (danger ? Colors.danger : Colors.surfaceAlt)
         : idleColor
    border.color: Colors.border
    border.width: Colors.borderWidth

    Text {
        anchors.centerIn: parent
        text: root.label
        color: root.active ? Colors.background : Colors.text
        font.family: Colors.fontFamily
        font.pixelSize: 11
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        width: parent.width - 10
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
