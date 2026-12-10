import Quickshell.Bluetooth
import QtQuick

Item {
    id: root

    property bool listOpen: false
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property var sortedDevices: root.btAdapter
        ? root.btAdapter.devices.values.slice().sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return a.name.localeCompare(b.name)
        })
        : []

    // Only actively scan while the picker is open, to not burn power idling.
    Binding {
        target: root.btAdapter
        property: "discovering"
        value: root.listOpen
        when: root.btAdapter !== null
    }
}
