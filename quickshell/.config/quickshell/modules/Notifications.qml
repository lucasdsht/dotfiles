import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick

// The notification daemon (org.freedesktop.Notifications): history, do not
// disturb, and a queue of toasts for the pill to show. Draws nothing itself.
// Don't run dunst/mako/etc alongside this.
//
// The history survives both kinds of restart:
// - hot reload (saving a file): the live notifications are kept by
//   keepOnReload, and the state below by PersistentProperties
// - full restart (reload.sh, logging out): it's saved to historyFile and read
//   back as plain copies. Their app is gone, so they have no actions: clicking
//   one just removes it.
Scope {
    id: root

    readonly property string historyFile: Quickshell.env("HOME") + "/.local/state/quickshell/notifications.json"
    readonly property int maxSaved: 100

    // Kept across hot reloads. Only plain values survive a reload (a JS
    // object or array comes back undefined), so those are kept as JSON text.
    PersistentProperties {
        id: persist
        reloadableId: "notificationState"
        property bool doNotDisturb: false
        property int unseen: 0
        property string arrivalsJson: "{}"   // live notification id -> arrival time (ms)
        property string archivedJson: "[]"   // restored copies, newest first
        property bool restored: false        // historyFile read (once per process)
    }
    readonly property var arrivals: JSON.parse(persist.arrivalsJson || "{}")
    readonly property var archived: JSON.parse(persist.archivedJson || "[]")
    function _setArchived(list) { persist.archivedJson = JSON.stringify(list) }

    property alias doNotDisturb: persist.doNotDisturb

    // Toasts waiting to be shown by the pill, oldest first
    property var queue: []

    // Notifications that arrived since the history was last opened
    property alias unseen: persist.unseen

    // Everything to list, newest first: live ones, then restored copies
    readonly property var history: server.trackedNotifications.values.slice().reverse().concat(root.archived)
    readonly property int count: root.history.length

    function toggleDnd() { root.doNotDisturb = !root.doNotDisturb }

    // Remove from the toast queue (it stays in history)
    function dismissPopup(notification) {
        root.queue = root.queue.filter(n => n !== notification)
    }

    // Empty the toast queue at once (everything stays in history)
    function dismissAllPopups() { root.queue = [] }

    // Remove one from the history
    function dismiss(notification) {
        if (notification.archived) root._setArchived(root.archived.filter(n => n !== notification))
        else notification.dismiss()
    }

    function clearAll() {
        const list = server.trackedNotifications.values.slice()
        for (const n of list) n.dismiss()
        root._setArchived([])
        root.queue = []
        root.unseen = 0
    }

    function markSeen() { root.unseen = 0 }

    // Notifications carry no timestamp, so remember when each one arrived
    function arrivedAt(notification) {
        if (notification && notification.archived) return new Date(notification.time)
        const t = notification && root.arrivals[notification.id]
        return t ? new Date(t) : new Date()
    }

    // Run the notification's default action if it has one, else just dismiss it
    function activate(notification) {
        const def = notification.archived ? null : notification.actions.find(a => a.identifier === "default")
        if (def) def.invoke()
        else root.dismiss(notification)
    }

    // (reassigned rather than edited in place, so the change is kept)
    function _setArrival(id, ms) {
        const a = Object.assign({}, root.arrivals)
        a[id] = ms
        // forget closed ones so this doesn't grow forever
        const live = new Set(server.trackedNotifications.values.map(n => n.id))
        live.add(id)
        for (const k of Object.keys(a)) if (!live.has(Number(k))) delete a[k]
        persist.arrivalsJson = JSON.stringify(a)
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => {
            notification.tracked = true
            notification.closed.connect(() => root.dismissPopup(notification))

            // Carried over from before a reload: back into the history as it
            // was, without a toast or counting as new again
            if (notification.lastGeneration) {
                if (!root.arrivals[notification.id]) root._setArrival(notification.id, Date.now())
                return
            }

            root._setArrival(notification.id, Date.now())
            root.unseen++
            if (!root.doNotDisturb)
                root.queue = [...root.queue, notification]
        }
    }

    // ---------- saving to disk (for full restarts) ----------

    // A picture that will still exist after a restart: a file, or an icon
    // name. Images apps send as data only live in this process.
    function _lasting(src) {
        src = String(src || "")
        if (src.startsWith("image://icon//")) src = src.slice("image://icon/".length)
        return src.startsWith("/") || src.startsWith("file:") || (src !== "" && !src.includes(":")) ? src : ""
    }

    function _copy(n) {
        return {
            archived: true,
            time: root.arrivedAt(n).getTime(),
            appName: n.appName || "",
            appIcon: root._lasting(n.appIcon),
            image: root._lasting(n.image),
            summary: n.summary || "",
            body: n.body || "",
            urgency: n.urgency,
            actions: []
        }
    }

    function _save() {
        if (!persist.restored) return   // don't overwrite the file before it's read
        const items = root.history.slice(0, root.maxSaved).map(n => n.archived ? n : root._copy(n))
        store.setText(JSON.stringify({ unseen: root.unseen, doNotDisturb: root.doNotDisturb, items: items }))
    }

    // save shortly after any change (several at once make one write)
    Timer { id: saveSoon; interval: 400; onTriggered: root._save() }
    onHistoryChanged: saveSoon.restart()
    onUnseenChanged: saveSoon.restart()
    onDoNotDisturbChanged: saveSoon.restart()

    FileView {
        id: store
        path: root.historyFile
        printErrors: false
        atomicWrites: true

        // read once per process: after a hot reload, persist already has it
        onLoaded: {
            if (persist.restored) return
            try {
                const saved = JSON.parse(store.text())
                root._setArchived((saved.items || []).map(n => Object.assign({}, n, { archived: true, actions: [] })))
                persist.unseen = saved.unseen || 0
                persist.doNotDisturb = !!saved.doNotDisturb
            } catch (e) {}
            persist.restored = true
        }
        onLoadFailed: persist.restored = true   // no file yet
        // it holds message text: readable by you only (each save writes a
        // new file, so this runs after every save)
        onSaved: Quickshell.execDetached(["chmod", "600", root.historyFile])
    }
}
