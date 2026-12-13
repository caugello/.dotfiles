pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon (org.freedesktop.Notifications). Feeds the bell dot,
// the notifications popover and the toast stack.
Singleton {
    id: notifs

    readonly property var list: server.trackedNotifications.values
    property bool unread: false
    property bool dnd: false         // silence toasts (critical still shows)
    property var toasts: []          // Notification objects currently shown as toasts
    property var arrived: ({})       // id -> Date.now()
    property real now: Date.now()    // ticks so "x min" labels refresh

    function ago(n) {
        const t = arrived[n?.id]
        if (!t) return ""
        const m = Math.floor((now - t) / 60000)
        if (m < 1) return "now"
        if (m < 60) return m + " min"
        const h = Math.floor(m / 60)
        return h < 24 ? h + " h" : Math.floor(h / 24) + " d"
    }

    function dropToast(n) { toasts = toasts.filter(t => t !== n) }
    function clearAll() { for (const n of list.slice()) n.dismiss() }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        persistenceSupported: true
        imageSupported: true            // screenshot previews, avatars

        onNotification: n => {
            n.tracked = true
            const a = Object.assign({}, notifs.arrived); a[n.id] = Date.now(); notifs.arrived = a
            notifs.unread = true
            if (!notifs.dnd || n.urgency === NotificationUrgency.Critical)
                notifs.toasts = [n].concat(notifs.toasts).slice(0, 4)
            n.closed.connect(() => notifs.dropToast(n))
        }
    }

    Timer { interval: 30000; running: true; repeat: true; onTriggered: notifs.now = Date.now() }
}
