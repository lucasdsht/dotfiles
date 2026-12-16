pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"

// Now playing: art, track, a seekable progress bar, controls, and a switch
// between players when several are open.
// Keys: Space play/pause, Left/Right seek 5 s, N next, P previous,
//       S shuffle, R repeat, Esc close.
Item {
    id: root

    signal done()
    signal openApp(var player)       // focus the player's window

    readonly property var player: Media.active

    implicitWidth: 380
    implicitHeight: col.implicitHeight + 28

    function reset() { keys.forceActiveFocus() }

    function cycleLoop() {
        const p = root.player
        if (!p || !p.loopSupported) return
        p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                    : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track
                    : MprisLoopState.None
    }
    function toggleShuffle() {
        if (root.player && root.player.shuffleSupported) root.player.shuffle = !root.player.shuffle
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: root.done()
        Keys.onLeftPressed: Media.seekBy(-5)
        Keys.onRightPressed: Media.seekBy(5)
        Keys.onSpacePressed: Media.toggle()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_N) Media.next()
            else if (event.key === Qt.Key_P) Media.previous()
            else if (event.key === Qt.Key_S) root.toggleShuffle()
            else if (event.key === Qt.Key_R) root.cycleLoop()
            else return
            event.accepted = true
        }
    }

    // nothing playing
    Text {
        visible: !root.player
        anchors.centerIn: parent
        text: "Nothing playing"
        color: Colors.textMuted
        font.family: Colors.fontFamily
        font.pixelSize: 13
    }

    ColumnLayout {
        id: col
        visible: !!root.player
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 10

        // ---- art | track | controls ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // art: click to jump to the player's window
            Item {
                Layout.preferredWidth: 56
                Layout.preferredHeight: 56

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: Colors.surfaceAlt
                    Text {
                        anchors.centerIn: parent
                        visible: art.status !== Image.Ready
                        text: Icons.music
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 22
                    }
                }
                Image {
                    id: art
                    anchors.fill: parent
                    source: Media.artUrl
                    sourceSize.width: 112
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Rectangle { id: artMask; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: parent
                    visible: art.status === Image.Ready
                    source: art
                    maskEnabled: true
                    maskSource: artMask
                    scale: artArea.containsMouse ? 1.05 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    id: artArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openApp(root.player)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: Media.title
                    elide: Text.ElideRight
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.ExtraBold
                }
                Text {
                    Layout.fillWidth: true
                    text: Media.artist
                    elide: Text.ElideRight
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                // the player app: click to jump to its window
                Text {
                    text: Icons.openApp + "  " + (root.player ? root.player.identity : "")
                    color: appArea.containsMouse ? Colors.accent : Qt.alpha(Colors.textMuted, 0.75)
                    font.family: Colors.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.4
                    MouseArea {
                        id: appArea
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openApp(root.player)
                    }
                }
            }

            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 2
                CtrlButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Icons.previous
                    enabled: !!root.player && (root.player.canGoPrevious || root.player.canSeek)
                    onClicked: Media.previous()
                }
                CtrlButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Media.playing ? Icons.pause : Icons.play
                    big: true
                    enabled: !!root.player && root.player.canTogglePlaying
                    onClicked: Media.toggle()
                }
                CtrlButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Icons.next
                    enabled: !!root.player && root.player.canGoNext
                    onClicked: Media.next()
                }
            }
        }

        // ---- shuffle | time ---bar--- time | repeat ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            CtrlButton {
                small: true
                visible: !!root.player && root.player.shuffleSupported
                icon: root.player && root.player.shuffle ? Icons.shuffle : Icons.shuffleOff
                on: !!root.player && root.player.shuffle
                onClicked: root.toggleShuffle()
            }

            Text {
                visible: track.visible
                text: Media.time(track.shown * (root.player ? root.player.length : 0))
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            Item {
                id: track
                Layout.fillWidth: true
                Layout.preferredHeight: 14
                visible: !!root.player && root.player.lengthSupported && root.player.length > 0
                readonly property bool canSeek: !!root.player && root.player.canSeek
                readonly property real progress: root.player && root.player.length > 0
                    ? Math.min(1, root.player.position / root.player.length) : 0
                // while dragging, show where you'll land
                property real dragProgress: -1
                readonly property real shown: dragProgress >= 0 ? dragProgress : progress

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seekArea.containsMouse || track.dragProgress >= 0 ? 6 : 4
                    radius: height / 2
                    color: Qt.alpha(Colors.textMuted, 0.2)
                    Behavior on height { NumberAnimation { duration: 100 } }

                    Rectangle {
                        width: parent.width * track.shown
                        height: parent.height
                        radius: parent.radius
                        color: Colors.accent
                    }
                }
                Rectangle {
                    visible: track.canSeek && (seekArea.containsMouse || track.dragProgress >= 0)
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width * track.shown - width / 2
                    width: 12; height: 12; radius: 6
                    color: Colors.accent
                }

                MouseArea {
                    id: seekArea
                    anchors.fill: parent
                    anchors.topMargin: -4
                    anchors.bottomMargin: -4
                    enabled: track.canSeek
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    function at(x) { return Math.max(0, Math.min(1, x / width)) }
                    onPressed: mouse => track.dragProgress = at(mouse.x)
                    onPositionChanged: mouse => { if (pressed) track.dragProgress = at(mouse.x) }
                    onReleased: mouse => {
                        root.player.position = at(mouse.x) * root.player.length
                        track.dragProgress = -1
                    }
                    onCanceled: track.dragProgress = -1
                }
            }
            // no length known: keep the row's shape
            Item { Layout.fillWidth: true; visible: !track.visible }

            Text {
                visible: track.visible
                text: Media.time(root.player ? root.player.length : 0)
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 10
                font.weight: Font.Medium
            }

            CtrlButton {
                small: true
                visible: !!root.player && root.player.loopSupported
                icon: !root.player ? Icons.repeatOff
                    : root.player.loopState === MprisLoopState.Track ? Icons.repeatOne
                    : root.player.loopState === MprisLoopState.Playlist ? Icons.repeat
                    : Icons.repeatOff
                on: !!root.player && root.player.loopState !== MprisLoopState.None
                onClicked: root.cycleLoop()
            }
        }

        // ---- other players ----
        Flow {
            Layout.fillWidth: true
            visible: Media.players.length > 1
            spacing: 6

            Repeater {
                model: Media.players
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool current: modelData === root.player
                    implicitWidth: chipRow.implicitWidth + 18
                    implicitHeight: 24
                    radius: 12
                    color: current ? Qt.alpha(Colors.accent, 0.2)
                         : chipArea.containsMouse ? Qt.alpha(Colors.text, 0.1) : Qt.alpha(Colors.text, 0.05)
                    border.width: current ? 1 : 0
                    border.color: Colors.accent

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 6
                        MediaBars {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: chip.modelData.isPlaying
                            playing: chip.modelData.isPlaying
                            barHeight: 9
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.identity
                            color: chip.current ? Colors.accent : Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 11
                            font.weight: chip.current ? Font.Bold : Font.Medium
                        }
                    }
                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Media.choose(chip.modelData)
                    }
                }
            }
        }
    }

    component CtrlButton: Rectangle {
        id: cb
        property string icon
        property bool big: false
        property bool small: false       // shuffle / repeat at the bar's ends
        property bool on: false          // shuffle / repeat active
        signal clicked()
        width: big ? 40 : small ? 26 : 32
        height: width
        radius: width / 2
        opacity: enabled ? 1 : 0.35
        color: big ? (cbArea.containsMouse ? Qt.lighter(Colors.accent, 1.1) : Colors.accent)
             : cbArea.containsMouse ? Qt.alpha(Colors.text, 0.1) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Text {
            anchors.centerIn: parent
            text: cb.icon
            color: cb.big ? Colors.background : cb.on ? Colors.accent : Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: cb.big ? 20 : cb.small ? 14 : 17
        }
        MouseArea {
            id: cbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cb.clicked()
        }
    }
}
