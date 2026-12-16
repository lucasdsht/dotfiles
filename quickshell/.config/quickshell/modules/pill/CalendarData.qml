pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Events for the dashboard calendar. scripts/calendar-sync.py downloads the
// iCal links listed in ~/.local/share/quickshell/calendars.conf (e.g. Google
// Calendar's secret iCal address) every 10 minutes into a cache read here.
Singleton {
    id: root

    readonly property string cacheFile: Quickshell.env("HOME") + "/.cache/quickshell/calendar.json"
    readonly property string confFile: Quickshell.env("HOME") + "/.local/share/quickshell/calendars.conf"

    property bool configured: false
    property string error: ""
    property var events: []
    property var calendars: []
    property bool syncing: sync.running

    // "2026-12-16" -> events on that day (multi-day events on each of their days)
    property var byDay: ({})

    function key(d) {
        const pad = n => (n < 10 ? "0" : "") + n
        return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
    }
    function on(date) { return root.byDay[root.key(date)] || [] }

    // all-day dates are "YYYY-MM-DD" (local); timed ones carry an offset
    function parse(s, allDay) {
        if (allDay) { const p = s.split("-"); return new Date(+p[0], +p[1] - 1, +p[2]) }
        return new Date(s)
    }

    function index() {
        const map = {}
        for (const ev of root.events) {
            const start = root.parse(ev.start, ev.allDay)
            const end = root.parse(ev.end, ev.allDay)
            ev.startDate = start
            ev.endDate = end
            const day = new Date(start.getFullYear(), start.getMonth(), start.getDate())
            // all-day ends are exclusive; a timed event ending at midnight doesn't spill over
            const last = ev.allDay ? new Date(end.getTime() - 1) : new Date(Math.max(start.getTime(), end.getTime() - 1))
            for (let n = 0; n < 62 && day <= last; n++) {
                const k = root.key(day)
                ;(map[k] = map[k] || []).push(ev)
                day.setDate(day.getDate() + 1)
            }
        }
        root.byDay = map
    }

    function refresh() { if (!sync.running) sync.running = true }

    Process {
        id: sync
        command: ["python3", Quickshell.shellDir + "/scripts/calendar-sync.py"]
        // the cache may not have existed (nothing to watch yet): read it now
        onExited: cache.reload()
    }
    Timer {
        interval: 10 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    FileView {
        id: cache
        path: root.cacheFile
        watchChanges: true
        printErrors: false      // missing until the first sync
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(cache.text())
                root.configured = !!data.configured
                root.error = data.error || ""
                root.calendars = data.calendars || []
                root.events = data.events || []
                root.index()
            } catch (e) {}
        }
    }
}
