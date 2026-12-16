pragma Singleton
import Quickshell
import Quickshell.Services.Mpris
import QtQuick

// The media player the pill shows and controls (MPRIS).
// Picks the one you chose in the media panel, else one that's playing, else
// the first with a track loaded.
Singleton {
    id: root

    // players with something loaded
    readonly property var players: Mpris.players.values.filter(p => p.trackTitle && p.trackTitle.length > 0)

    property string chosenId: ""          // dbusName picked in the media panel
    readonly property var active: {
        const chosen = root.players.find(p => p.dbusName === root.chosenId)
        return chosen || root.players.find(p => p.isPlaying) || root.players[0] || null
    }
    readonly property bool hasPlayer: active !== null
    readonly property bool playing: !!active && active.isPlaying

    readonly property string title: active ? active.trackTitle : ""
    readonly property string artist: active ? (active.trackArtist || active.identity || "") : ""
    readonly property string album: active ? (active.trackAlbum || "") : ""
    readonly property string artUrl: active ? (active.trackArtUrl || "") : ""

    // MPRIS doesn't push position updates: ask for them while playing
    Timer {
        running: root.playing && root.active.positionSupported
        interval: 1000
        repeat: true
        onTriggered: root.active.positionChanged()
    }

    function choose(player) { root.chosenId = player ? player.dbusName : "" }
    function toggle() { if (root.active && root.active.canTogglePlaying) root.active.togglePlaying() }
    function next() { if (root.active && root.active.canGoNext) root.active.next() }
    function previous() {
        if (!root.active) return
        // like most players: restart the track unless it just started
        if (root.active.canSeek && root.active.position > 5) root.active.position = 0
        else if (root.active.canGoPrevious) root.active.previous()
    }
    function seekBy(seconds) {
        if (!root.active || !root.active.canSeek) return
        root.active.position = Math.max(0, Math.min(root.active.length, root.active.position + seconds))
    }

    // 3:07, 1:02:45
    function time(seconds) {
        const s = Math.max(0, Math.floor(seconds || 0))
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60
        const pad = n => (n < 10 ? "0" : "") + n
        return (h > 0 ? h + ":" + pad(m) : m) + ":" + pad(sec)
    }
}
