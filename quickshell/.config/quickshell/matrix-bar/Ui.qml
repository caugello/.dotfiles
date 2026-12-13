pragma Singleton
import QtQuick
import Quickshell

// Which widget popover is open, where, and shared toggles.
Singleton {
    id: ui
    property string openPanel: ""    // "", volume, network, bluetooth, system, clock, media, battery, power, notifs, window
    property var screen: null
    property real anchorX: -1        // screen x of the clicked bar item's centre (-1 = right-align)

    property bool caffeine: false    // idle inhibitor (battery widget)

    signal glitchLogo()              // ipc: make every bar's launcher glyph scramble now

    // a click on the bar item that owns the open popover first clears the
    // focus grab (closing it); swallow the toggle that immediately follows
    property string lastClosed: ""
    property real lastClosedAt: 0

    function toggle(name, scr, x) {
        if (openPanel === name) { openPanel = ""; return }
        if (lastClosed === name && Date.now() - lastClosedAt < 300) { lastClosed = ""; return }
        screen = scr ?? null
        anchorX = x ?? -1
        openPanel = name
    }

    function close() {
        lastClosed = openPanel
        lastClosedAt = Date.now()
        openPanel = ""
    }

    function run(cmd) {
        Quickshell.execDetached(["bash", "-c", cmd])
    }
}
