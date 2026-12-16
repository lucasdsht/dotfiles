import Quickshell
import Quickshell.Services.Notifications
import QtQuick

// The notification daemon (org.freedesktop.Notifications): history, do not
// disturb, and a queue of toasts for the pill to show. Draws nothing itself.
// Don't run dunst/mako/etc alongside this.
Scope {
    id: root

    property bool doNotDisturb: false

    // Toasts waiting to be shown by the pill, oldest first
    property var queue: []

    // Notifications that arrived since the history was last opened
    property int unseen: 0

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

    // Notifications carry no timestamp, so remember when each one arrived
    property var _arrivals: ({})
    function arrivedAt(notification) {
        return (notification && root._arrivals[notification.id]) || new Date()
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
            root._arrivals[notification.id] = new Date()
            root.unseen++
            if (!root.doNotDisturb)
                root.queue = [...root.queue, notification]
            notification.closed.connect(() => root.dismissPopup(notification))
        }
    }
}
