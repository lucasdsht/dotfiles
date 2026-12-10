pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../theme"

// Shared base for toggleable popup widgets: a PanelWindow with a
// click-outside-to-close catcher and a card that slides in from a given
// edge and fades. Widgets provide their own content as direct children
// (reparented into the card via the default `content` property) and get
// show()/hide()/toggle() for free.
//
// visible: false is instant, so hide() keeps the window mapped for
// `closeDuration` ms (via closeTimer) to let the close animation play
// before actually unmapping.
PanelWindow {
    id: root
    visible: false
    color: "transparent"

    property string edge: "left"          // "left" | "right" | "top" | "bottom" | "center"
    property int panelWidth: 340
    property int panelHeight: 460
    property int margin: 16
    property int slideDistance: 400
    property bool dimBackdrop: false
    property bool keyboardExclusive: false
    property string panelNamespace: "quickshell:popup"
    property int closeDuration: 220
    property string squareCorners: "none"  // "none" | "left" | "right"

    readonly property bool panelOpen: root._open
    property bool _open: false

    default property alias content: contentContainer.data

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.keyboardExclusive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: root.panelNamespace

    function toggle() { root.visible ? root.hide() : root.show() }

    function show() {
        root.visible = true
        root._open = true
    }

    function hide() {
        root._open = false
        closeTimer.restart()
    }

    Timer {
        id: closeTimer
        interval: root.closeDuration
        onTriggered: root.visible = false
    }

    MouseArea {
        id: catcher
        anchors.fill: parent
        onClicked: root.hide()

        Rectangle {
            anchors.fill: parent
            color: Colors.overlay
            visible: root.dimBackdrop
            opacity: root.panelOpen ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 180 }
            }
        }

        Rectangle {
            id: card
            width: root.panelWidth
            height: root.panelHeight
            radius: Colors.radius
            topLeftRadius: root.squareCorners === "left" ? 0 : Colors.radius
            bottomLeftRadius: root.squareCorners === "left" ? 0 : Colors.radius
            topRightRadius: root.squareCorners === "right" ? 0 : Colors.radius
            bottomRightRadius: root.squareCorners === "right" ? 0 : Colors.radius
            color: Colors.surface
            border.color: Colors.border
            border.width: Colors.borderWidth
            opacity: root.panelOpen ? 1 : 0

            // Plain x/y instead of anchors: QML anchors don't support
            // cleanly toggling between conflicting anchor-line combinations
            // (left vs horizontalCenter etc) based on `edge`.
            readonly property real openX: {
                if (root.edge === "left") return root.margin
                if (root.edge === "right") return catcher.width - root.panelWidth - root.margin
                return (catcher.width - root.panelWidth) / 2
            }
            readonly property real openY: {
                if (root.edge === "top") return root.margin
                if (root.edge === "bottom") return catcher.height - root.panelHeight - root.margin
                return (catcher.height - root.panelHeight) / 2
            }
            readonly property real closedX: {
                if (root.edge === "left") return -root.slideDistance
                if (root.edge === "right") return catcher.width + root.slideDistance
                return openX
            }
            readonly property real closedY: {
                if (root.edge === "top") return -root.slideDistance
                if (root.edge === "bottom") return catcher.height + root.slideDistance
                return openY
            }

            x: root.panelOpen ? openX : closedX
            y: root.panelOpen ? openY : closedY

            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180 } }

            MouseArea {
                anchors.fill: parent // absorb clicks, don't let them close the panel
            }

            Item {
                id: contentContainer
                anchors.fill: parent
            }
        }
    }
}
