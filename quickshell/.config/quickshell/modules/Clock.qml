import Quickshell
import Quickshell.Wayland
import QtQuick
import "../theme"

// Always-on, click-through. Anchoring only "top" (no left/right) is
// what centers it horizontally under wlr-layer-shell.
PanelWindow {
    id: root
    color: "transparent"

    anchors {
        top: true
    }
    margins.top: 5

    implicitWidth: clockText.implicitWidth + 36
    implicitHeight: clockText.implicitHeight + 16

    // don't reserve screen space, don't take focus
    // exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:clock"

    // empty region = nothing here is clickable, every click passes
    // straight through to whatever's on the desktop underneath
    mask: Region {}

    property string time: ""

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.time = Qt.formatDateTime(new Date(), "hh:mm")
    }

    Rectangle {
        anchors.fill: parent
        radius: Colors.radius
        color: Colors.surface
        border.width: Colors.borderWidth
        border.color: Colors.border

        Text {
            id: clockText
            anchors.centerIn: parent
            text: root.time
            color: Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 16
        }
    }
}
