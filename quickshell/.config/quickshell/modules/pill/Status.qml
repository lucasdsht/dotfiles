pragma Singleton
import Quickshell
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

// Everything the pill shows about the system, in one place.
Singleton {
    id: root

    // --- time ---
    property date now: new Date()
    readonly property string time: Qt.formatDateTime(now, "hh:mm")
    readonly property string date: Qt.formatDateTime(now, "ddd d MMM")

    property Timer _clock: Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    // --- volume (PipeWire default output) ---
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool audioReady: !!(sink && sink.audio)
    readonly property real volume: audioReady ? sink.audio.volume : 0
    readonly property bool muted: audioReady ? sink.audio.muted : false
    readonly property string volumeIcon:
        muted || volume === 0 ? Icons.volumeMute : volume < 0.4 ? Icons.volumeLow : Icons.volume

    property PwObjectTracker _tracker: PwObjectTracker { objects: [root.sink] }

    // --- battery ---
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!(battery && battery.isLaptopBattery && battery.isPresent)
    readonly property real batteryLevel: hasBattery ? battery.percentage : 0
    readonly property bool charging: hasBattery
        && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged)
    readonly property string batteryIcon:
        charging ? Icons.charging : batteryLevel < 0.2 ? Icons.batteryLow : Icons.battery

    // --- network ---
    readonly property var netDevice: {
        let wifi = null
        for (const d of Networking.devices.values) {
            if (!d.connected) continue
            if (d.type === DeviceType.Wired) return d
            if (d.type === DeviceType.Wifi) wifi = d
        }
        return wifi
    }
    readonly property string networkName: {
        if (!netDevice) return "offline"
        if (netDevice.type === DeviceType.Wired) return "wired"
        for (const n of netDevice.networks.values)
            if (n.connected) return n.name
        return netDevice.name
    }
    readonly property string networkIcon:
        !netDevice ? Icons.wifiOff : netDevice.type === DeviceType.Wired ? Icons.ethernet : Icons.wifi
}
