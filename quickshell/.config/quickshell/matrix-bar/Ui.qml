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
    property var trayItem: null      // SystemTrayItem whose menu the "tray" popover shows

    // on-screen display (volume / mic / brightness)
    property string osdKind: ""      // "volume" | "mic" | "brightness"
    property real osdValue: 0        // 0..1 (volume may exceed 1)
    property bool osdMuted: false
    property real osdAt: 0
    function osd(kind, value, muted) {
        osdKind = kind; osdValue = value; osdMuted = muted ?? false; osdAt = Date.now()
    }

    signal glitchLogo()
    signal brightnessStep(string step)   // "5%+", "5%-", "40%" — handled by Osd              // ipc: make every bar's launcher glyph scramble now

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
