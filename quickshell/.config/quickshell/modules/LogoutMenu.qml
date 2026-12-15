pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../components"
import "../theme"

PopupPanel {
    id: root

    edge: "right"
    panelWidth: 112
    panelHeight: 424
    margin: 0
    slideDistance: 200
    dimBackdrop: true
    keyboardExclusive: true
    panelNamespace: "quickshell:logout"
    squareCorners: "right"

    Column {
        anchors.centerIn: parent
        spacing: 14

        Repeater {
            model: [
                { label: "",     cmd: ["qs", "ipc", "call", "lockscreen", "lock"] },
                { label: "󰤄",  cmd: ["systemctl", "suspend"] },
                { label: "pp",   cmd: ["hyprctl", "dispatch", "exit"] },
                { label: "",   cmd: ["systemctl", "reboot"] },
                { label: "⏻", cmd: ["systemctl", "poweroff"] }
            ]

            delegate: Tile {
                id: actionDelegate
                required property var modelData

                width: 72
                height: 72
                label: actionDelegate.modelData.label
                idleColor: "transparent"

                onClicked: {
                    root.hide()
                    Quickshell.execDetached(actionDelegate.modelData.cmd)
                }
            }
        }
    }
}
