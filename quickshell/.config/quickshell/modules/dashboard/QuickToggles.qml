pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../../components"

RowLayout {
    id: root

    property var notifications: null
    property var wifiState: null
    property var btState: null
    property real cpuUsage: 0
    property real ramUsage: 0
    property real diskUsage: 0

    Layout.fillWidth: true

    RowLayout {
        spacing: 10

        Repeater {
            model: [
                { id: "wifi", icon: "" },
                { id: "bluetooth", icon: "" },
                { id: "dnd", icon: "" }
            ]

            delegate: Tile {
                id: toggleDelegate
                required property var modelData

                width: 46
                height: 46
                label: toggleDelegate.modelData.icon
                active: (toggleDelegate.modelData.id === "dnd"
                        && root.notifications && root.notifications.doNotDisturb)
                    || (toggleDelegate.modelData.id === "wifi"
                        && (Networking.wifiEnabled || (root.wifiState && root.wifiState.listOpen)))
                    || (toggleDelegate.modelData.id === "bluetooth"
                        && ((root.btState && root.btState.btAdapter && root.btState.btAdapter.enabled)
                            || (root.btState && root.btState.listOpen)))

                onClicked: {
                    if (toggleDelegate.modelData.id === "dnd" && root.notifications) {
                        root.notifications.toggleDnd()
                    } else if (toggleDelegate.modelData.id === "wifi" && root.wifiState) {
                        root.wifiState.listOpen = !root.wifiState.listOpen
                    } else if (toggleDelegate.modelData.id === "bluetooth" && root.btState) {
                        root.btState.listOpen = !root.btState.listOpen
                    } else {
                        console.log(toggleDelegate.modelData.id + " clicked — not wired up yet")
                    }
                }
            }
        }
    }

    Item { Layout.fillWidth: true } // spacer

    RowLayout {
        spacing: 10

        StatRing { value: root.cpuUsage; icon: "" }
        StatRing { value: root.ramUsage; icon: "" }
        StatRing { value: root.diskUsage; icon: "" }
    }
}
