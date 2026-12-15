pragma ComponentBehavior: Bound

import Quickshell.Services.Mpris
import QtQuick.Layouts
import "dashboard"
import "../components"

PopupPanel {
    id: root

    edge: "left"
    panelWidth: 400
    panelHeight: 860
    margin: 0
    slideDistance: 400
    keyboardExclusive: true
    panelNamespace: "quickshell:dashboard"
    squareCorners: "left"

    property var notifications: null

    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    // A player can be registered on the bus (app open) with no track loaded
    // (e.g. Spotify idle) -- only show the widget once there's something real.
    readonly property bool hasActiveMedia: root.player !== null && root.player.trackTitle.length > 0

    SystemStats { id: systemStats }
    WifiState { id: wifiState }
    BluetoothState { id: btState }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        ProfileHeader {
            uptimeText: systemStats.uptimeText
        }

        Divider { Layout.fillWidth: true }

        NotificationsSection {
            Layout.fillHeight: true
            notifications: root.notifications
        }

        Divider { Layout.fillWidth: true; visible: root.hasActiveMedia }

        MediaPlayerWidget {
            player: root.player
            hasActiveMedia: root.hasActiveMedia
        }

        Divider { Layout.fillWidth: true }

        QuickToggles {
            notifications: root.notifications
            wifiState: wifiState
            btState: btState
            cpuUsage: systemStats.cpuUsage
            ramUsage: systemStats.ramUsage
            diskUsage: systemStats.diskUsage
        }

        WifiPicker { wifiState: wifiState }

        BluetoothPicker { btState: btState }
    }
}
