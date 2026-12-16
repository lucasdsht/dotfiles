import Quickshell
import Quickshell.Services.Notifications
import QtQuick

// The notification daemon (org.freedesktop.Notifications): history, do not
// disturb, and a queue of toasts for the pill to show. Draws nothing itself.
// Don't run dunst/mako/etc alongside this.
Scope {
    id: root

    // Kept across hot reloads (a config save, or Hyprland's config reload
    // hook): the history itself survives through keepOnReload below.
    PersistentProperties {
        id: persist
        reloadableId: "notificationState"
        property bool doNotDisturb: false
        property int unseen: 0
        property var arrivals: ({})   // notification id -> arrival time (ms)
    }

    property alias doNotDisturb: persist.doNotDisturb

    // Toasts waiting to be shown by the pill, oldest first
    property var queue: []

    // Notifications that arrived since the history was last opened
    property alias unseen: persist.unseen

    readonly property alias trackedNotifications: server.trackedNotifications
    readonly property int count: server.trackedNotifications.values.length

    function toggleDnd() { root.doNotDisturb = !root.doNotDisturb }

    // Remove from the toast queue (it stays in history)
    function dismissPopup(notification) {
        root.queue = root.queue.filter(n => n !== notification)
    }

    // Empty the toast queue at once (everything stays in history)
    function dismissAllPopups() { root.queue = [] }

    function clearAll() {
        const list = server.trackedNotifications.values.slice()
        for (const n of list) n.dismiss()
        root.queue = []
        root.unseen = 0
    }

    function markSeen() { root.unseen = 0 }

    // (reassigned rather than edited in place, so the change is kept)
    function _setArrival(id, ms) {
        const a = Object.assign({}, persist.arrivals)
        a[id] = ms
        // forget closed ones so this doesn't grow forever
        const live = new Set(server.trackedNotifications.values.map(n => n.id))
        live.add(id)
        for (const k of Object.keys(a)) if (!live.has(Number(k))) delete a[k]
        persist.arrivals = a
    }

    // Notifications carry no timestamp, so remember when each one arrived
    function arrivedAt(notification) {
        const t = notification && persist.arrivals[notification.id]
        return t ? new Date(t) : new Date()
    }

    // Run the notification's default action if it has one, else just dismiss it
    function activate(notification) {
        const def = notification.actions.find(a => a.identifier === "default")
        if (def) def.invoke()
        else notification.dismiss()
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
                if (!persist.arrivals[notification.id]) root._setArrival(notification.id, Date.now())
                return
            }

            root._setArrival(notification.id, Date.now())
            root.unseen++
            if (!root.doNotDisturb)
                root.queue = [...root.queue, notification]
        }
    }
}
