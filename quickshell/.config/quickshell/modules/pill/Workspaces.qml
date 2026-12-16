pragma ComponentBehavior: Bound

import Quickshell.Hyprland
import QtQuick
import "../../theme"

// Dots for workspaces 1..N; the one shown on this screen stretches into a
// small bar.
// N grows to cover the highest workspace in use (at least `minCount`).
Row {
    id: root

    property int minCount: 5
    property bool interactive: false   // click to switch (hover face only)
    // the screen this row is on: its shown workspace gets the bar
    property var monitor: null

    readonly property int focusedId: root.monitor && root.monitor.activeWorkspace ? root.monitor.activeWorkspace.id
                                   : Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property int count: {
        let n = root.minCount
        for (const w of Hyprland.workspaces.values)
            if (w.id > n && w.id <= 10) n = w.id
        return n
    }

    function occupied(id) {
        for (const w of Hyprland.workspaces.values)
            if (w.id === id) return w.toplevels.values.length > 0
        return false
    }

    spacing: 5

    Repeater {
        model: root.count

        delegate: Rectangle {
            id: dot
            required property int index
            readonly property int wsId: index + 1
            readonly property bool focused: wsId === root.focusedId

            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            width: focused ? 18 : 6
            height: 6
            radius: 3
            color: focused ? Colors.accent
                 : root.occupied(wsId) ? Colors.text
                 : Qt.alpha(Colors.textMuted, 0.35)

            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180 } }

            MouseArea {
                enabled: root.interactive
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                // Lua configs take a Lua dispatcher expression instead of "workspace N"
                onClicked: Hyprland.dispatch(Hyprland.usingLua
                    ? "hl.dsp.focus({ workspace = " + dot.wsId + " })"
                    : "workspace " + dot.wsId)
            }
        }
    }
}
