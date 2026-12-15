pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../dashboard"

// Control centre inside the pill: who/uptime, volume and brightness sliders,
// Wi-Fi / Bluetooth / Do-not-disturb toggles (with their pickers), the
// current media player, and CPU / RAM / disk.
Item {
    id: root

    required property var notifications
    property bool shown: false     // polls stats only while visible

    signal done()
    signal openNotifications()
    signal openPower()

    // A secured network was picked: show the password page instead
    readonly property var passwordNetwork: wifiState.pendingPasswordNetwork

    implicitWidth: 420
    implicitHeight: passwordNetwork ? passwordPage.implicitHeight : content.implicitHeight + 32

    // "" | "wifi" | "bluetooth": which picker is expanded under the toggles
    property string picker: ""

    function reset() {
        root.picker = ""
        wifiState.pendingPasswordNetwork = null
        brightnessRead.running = true
        keys.forceActiveFocus()
    }

    SystemStats { id: stats; active: root.shown }
    WifiState { id: wifiState; listOpen: root.picker === "wifi" }
    BluetoothState { id: btState; listOpen: root.picker === "bluetooth" }

    // Prefer a player that's playing; skip players with nothing loaded
    readonly property var player: {
        const ps = Mpris.players.values.filter(p => p.trackTitle && p.trackTitle.length > 0)
        return ps.find(p => p.isPlaying) || ps[0] || null
    }

    // ---- brightness (brightnessctl) ----
    property real brightness: -1   // -1 = no backlight / unknown
    Process {
        id: brightnessRead
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = parseInt((this.text.split(",")[3] || "").replace("%", ""))
                root.brightness = isNaN(pct) ? -1 : pct / 100
            }
        }
    }
    function setBrightness(v) {
        root.brightness = v
        Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(v * 100)) + "%"])
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: root.picker !== "" ? root.picker = "" : root.done()
    }

    WifiPasswordPage {
        id: passwordPage
        anchors.fill: parent
        visible: root.passwordNetwork !== null
        network: root.passwordNetwork
        onBack: {
            wifiState.pendingPasswordNetwork = null
            keys.forceActiveFocus()
        }
    }

    ColumnLayout {
        id: content
        visible: root.passwordNetwork === null
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 14

        // ---------- header ----------
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Item {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44

                Image {
                    id: avatar
                    anchors.fill: parent
                    source: "file://" + Quickshell.env("HOME") + "/Pictures/avatar.png"
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }
                Rectangle { id: avatarMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: parent
                    source: avatar
                    maskEnabled: true
                    maskSource: avatarMask
                    visible: avatar.status === Image.Ready
                }
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    visible: avatar.status !== Image.Ready
                    color: Qt.alpha(Colors.accent, 0.2)
                    Text {
                        anchors.centerIn: parent
                        text: (Quickshell.env("USER") || "?").charAt(0).toUpperCase()
                        color: Colors.accent
                        font.family: Colors.fontFamily
                        font.pixelSize: 18
                        font.bold: true
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: Quickshell.env("USER") || "user"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                }
                Text {
                    text: "up " + stats.uptimeText + "  ·  " + Status.date
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }
            }

            RoundButton {
                icon: Icons.bell
                badge: root.notifications.unseen
                onClicked: root.openNotifications()
            }
        }

        // ---------- sliders ----------
        Slider {
            Layout.fillWidth: true
            icon: Status.volumeIcon
            value: Status.muted ? 0 : Status.volume
            enabled: Status.audioReady
            onIconClicked: if (Status.audioReady) Status.sink.audio.muted = !Status.sink.audio.muted
            onMoved: v => {
                if (!Status.audioReady) return
                Status.sink.audio.muted = false
                Status.sink.audio.volume = v
            }
        }

        Slider {
            Layout.fillWidth: true
            visible: root.brightness >= 0
            icon: Icons.brightness
            value: Math.max(0, root.brightness)
            onMoved: v => root.setBrightness(v)
        }

        // ---------- toggles ----------
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            Toggle {
                Layout.fillWidth: true
                icon: Networking.wifiEnabled ? Icons.wifi : Icons.wifiOff
                title: "Wi-Fi"
                subtitle: !Networking.wifiEnabled ? "Off" : Status.networkName
                on: Networking.wifiEnabled
                hasPicker: true
                expanded: root.picker === "wifi"
                onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                onExpand: root.picker = root.picker === "wifi" ? "" : "wifi"
            }

            Toggle {
                readonly property var adapter: btState.btAdapter
                readonly property var connected: adapter ? adapter.devices.values.filter(d => d.connected) : []
                Layout.fillWidth: true
                icon: adapter && adapter.enabled ? Icons.bluetooth : Icons.bluetoothOff
                title: "Bluetooth"
                subtitle: !adapter ? "No adapter" : !adapter.enabled ? "Off"
                        : connected.length > 0 ? connected[0].name : "On"
                on: !!adapter && adapter.enabled
                hasPicker: true
                expanded: root.picker === "bluetooth"
                onToggled: if (adapter) adapter.enabled = !adapter.enabled
                onExpand: root.picker = root.picker === "bluetooth" ? "" : "bluetooth"
            }

            Toggle {
                Layout.fillWidth: true
                icon: root.notifications.doNotDisturb ? Icons.bellOff : Icons.bell
                title: "Do not disturb"
                subtitle: root.notifications.doNotDisturb ? "On" : "Off"
                on: root.notifications.doNotDisturb
                onToggled: root.notifications.toggleDnd()
            }

            Toggle {
                Layout.fillWidth: true
                icon: Icons.power
                title: "Power"
                subtitle: Status.hasBattery
                        ? Math.round(Status.batteryLevel * 100) + "%" + (Status.charging ? " · charging" : "")
                        : "Session"
                on: false
                onToggled: root.openPower()
            }
        }

        // ---------- pickers (reused from the old dashboard) ----------
        Rectangle {
            Layout.fillWidth: true
            visible: root.picker !== ""
            implicitHeight: pickerCol.implicitHeight + 20
            radius: 16
            color: Colors.surface

            ColumnLayout {
                id: pickerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                WifiPicker { wifiState: wifiState }
                BluetoothPicker { btState: btState }
            }
        }

        // ---------- media ----------
        Rectangle {
            Layout.fillWidth: true
            visible: root.player !== null
            implicitHeight: 64
            radius: 16
            color: Colors.surface

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    radius: 10
                    color: Colors.surfaceAlt
                    clip: true
                    Text {
                        anchors.centerIn: parent
                        text: Icons.music
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 18
                    }
                    Image {
                        anchors.fill: parent
                        source: root.player ? root.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: root.player ? root.player.trackTitle : ""
                        elide: Text.ElideRight
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.player ? (root.player.trackArtist || root.player.identity) : ""
                        elide: Text.ElideRight
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                    }
                }

                IconButton { icon: Icons.previous; onClicked: root.player.previous() }
                IconButton {
                    icon: root.player && root.player.isPlaying ? Icons.pause : Icons.play
                    big: true
                    onClicked: root.player.togglePlaying()
                }
                IconButton { icon: Icons.next; onClicked: root.player.next() }
            }
        }

        // ---------- system ----------
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Stat { Layout.fillWidth: true; icon: Icons.cpu; label: "CPU"; value: stats.cpuUsage }
            Stat { Layout.fillWidth: true; icon: Icons.memory; label: "RAM"; value: stats.ramUsage }
            Stat { Layout.fillWidth: true; icon: Icons.disk; label: "Disk"; value: stats.diskUsage }
        }
    }

    // ================= components =================

    // Icon + track; click or drag to set. value is 0..1
    component Slider: Item {
        id: slider
        property string icon
        property real value: 0
        signal moved(real v)
        signal iconClicked()

        implicitHeight: 36

        Rectangle {
            id: iconBtn
            width: 36; height: 36; radius: 18
            color: iconArea.containsMouse ? Colors.surfaceAlt : Colors.surface
            Text {
                anchors.centerIn: parent
                text: slider.icon
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 16
            }
            MouseArea {
                id: iconArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: slider.iconClicked()
            }
        }

        Rectangle {
            id: track
            anchors.left: iconBtn.right
            anchors.leftMargin: 12
            anchors.right: pct.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 8
            radius: 4
            color: Colors.surface

            Rectangle {
                width: Math.max(height, track.width * slider.value)
                height: parent.height
                radius: 4
                color: Colors.accent
            }
            Rectangle {   // knob
                x: track.width * slider.value - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 14; height: 14; radius: 7
                color: Colors.text
                visible: dragArea.containsMouse || dragArea.pressed
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                anchors.margins: -10
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function update(mx) {
                    slider.moved(Math.max(0, Math.min(1, (mx - 10) / track.width)))
                }
                onPressed: mouse => update(mouse.x)
                onPositionChanged: mouse => { if (pressed) update(mouse.x) }
                onWheel: wheel => slider.moved(Math.max(0, Math.min(1,
                             slider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
            }
        }

        Text {
            id: pct
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            horizontalAlignment: Text.AlignRight
            text: Math.round(slider.value * 100)
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
        }
    }

    // Big pill toggle: click the body to switch, the chevron to expand a picker
    component Toggle: Rectangle {
        id: tog
        property string icon
        property string title
        property string subtitle
        property bool on: false
        property bool expanded: false
        signal toggled()
        signal expand()
        property bool hasPicker: false

        implicitHeight: 56
        radius: 18
        color: tog.on ? Colors.accent : togArea.containsMouse ? Colors.surfaceAlt : Colors.surface
        Behavior on color { ColorAnimation { duration: 150 } }

        MouseArea {
            id: togArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tog.toggled()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 6
            spacing: 10

            Text {
                text: tog.icon
                color: tog.on ? Colors.background : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 18
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: tog.title
                    elide: Text.ElideRight
                    color: tog.on ? Colors.background : Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: tog.subtitle
                    elide: Text.ElideRight
                    color: tog.on ? Qt.alpha(Colors.background, 0.75) : Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }
            }

            // chevron, only for toggles that handle expand()
            Rectangle {
                visible: tog.hasPicker
                Layout.preferredWidth: 32
                Layout.preferredHeight: 44
                radius: 14
                color: chevArea.containsMouse ? Qt.alpha(tog.on ? Colors.background : Colors.text, 0.12) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: Icons.chevron
                    rotation: tog.expanded ? 90 : 0
                    Behavior on rotation { NumberAnimation { duration: 150 } }
                    color: tog.on ? Colors.background : Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                }
                MouseArea {
                    id: chevArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tog.expand()
                }
            }
        }
    }

    component IconButton: Rectangle {
        id: ib
        property string icon
        property bool big: false
        signal clicked()
        width: big ? 38 : 30
        height: width
        radius: width / 2
        color: big ? Colors.accent : ibArea.containsMouse ? Colors.surfaceAlt : "transparent"
        Text {
            anchors.centerIn: parent
            text: ib.icon
            color: ib.big ? Colors.background : Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: ib.big ? 18 : 16
        }
        MouseArea {
            id: ibArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ib.clicked()
        }
    }

    component RoundButton: Rectangle {
        id: rb
        property string icon
        property int badge: 0
        signal clicked()
        width: 36; height: 36; radius: 18
        color: rbArea.containsMouse ? Colors.surfaceAlt : Colors.surface
        Text {
            anchors.centerIn: parent
            text: rb.icon
            color: Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 16
        }
        Rectangle {
            visible: rb.badge > 0
            anchors.right: parent.right
            anchors.top: parent.top
            width: Math.max(16, badgeText.implicitWidth + 8); height: 16; radius: 8
            color: Colors.accent
            Text {
                id: badgeText
                anchors.centerIn: parent
                text: rb.badge
                color: Colors.background
                font.family: Colors.fontFamily
                font.pixelSize: 10
                font.bold: true
            }
        }
        MouseArea {
            id: rbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rb.clicked()
        }
    }

    // icon, label and a thin usage bar
    component Stat: Rectangle {
        id: st
        property string icon
        property string label
        property real value: 0   // 0..100
        implicitHeight: 54
        radius: 16
        color: Colors.surface

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: st.icon
                    color: st.value > 85 ? Colors.danger : Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                }
                Text {
                    Layout.fillWidth: true
                    text: st.label
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }
                Text {
                    text: Math.round(st.value) + "%"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 4
                radius: 2
                color: Colors.surfaceAlt
                Rectangle {
                    width: parent.width * Math.min(1, st.value / 100)
                    height: parent.height
                    radius: 2
                    color: st.value > 85 ? Colors.danger : Colors.accent
                    Behavior on width { NumberAnimation { duration: 300 } }
                }
            }
        }
    }
}
