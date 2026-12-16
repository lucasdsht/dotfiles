import QtQuick
import "../../theme"

// A soft rounded group inside the hover face; children are laid out in a row
Rectangle {
    id: island
    default property alias content: islandRow.data
    property alias spacing: islandRow.spacing
    property bool hoverable: false
    signal clicked()

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    implicitWidth: islandRow.implicitWidth + (hoverable ? 24 : 6)
    implicitHeight: 28
    radius: 14
    color: hoverable && islandArea.containsMouse ? Qt.alpha(Colors.text, 0.1) : Qt.alpha(Colors.text, 0.05)
    Behavior on color { ColorAnimation { duration: 120 } }

    MouseArea {
        id: islandArea
        anchors.fill: parent
        enabled: island.hoverable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: island.clicked()
    }

    Row {
        id: islandRow
        anchors.centerIn: parent
        spacing: 8
    }
}
