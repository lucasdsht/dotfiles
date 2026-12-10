import Quickshell.Networking
import QtQuick

Item {
    id: root

    property bool listOpen: false
    property var pendingPasswordNetwork: null

    readonly property var wifiDevice: {
        const devices = Networking.devices.values
        for (const d of devices) {
            if (d.type === DeviceType.Wifi) return d
        }
        return null
    }

    readonly property var sortedNetworks: root.wifiDevice
        ? root.wifiDevice.networks.values.slice().sort((a, b) => b.signalStrength - a.signalStrength)
        : []

    // Only actively scan while the picker is open, to not burn power idling.
    Binding {
        target: root.wifiDevice
        property: "scannerEnabled"
        value: root.listOpen
        when: root.wifiDevice !== null
    }
}
