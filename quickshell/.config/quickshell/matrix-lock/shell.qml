// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX LOCK — session lock screen (ext-session-lock), PAM via /etc/pam.d/hyprlock.
//  One-shot: started by lock.sh, exits after a successful unlock, so a crash
//  in the bar can never take the lock down with it.
//
//  Lock:     ~/.config/quickshell/matrix-lock/lock.sh   (falls back to hyprlock)
//  Preview:  MATRIX_LOCK_PREVIEW=1 qs -c matrix-lock    (normal window, no lock)
//  Test:     MATRIX_LOCK_TEST=1 qs -c matrix-lock       (real lock, self-releases after 20s,
//                                                       logs focus/key arrival + PAM result)
//  Recovery if it ever dies while locked (screen goes red "lockdead"):
//            switch to a TTY (Ctrl+Alt+F3), log in, run
//            WAYLAND_DISPLAY=wayland-1 hyprlock      (misc.allow_session_lock_restore is on)
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property bool preview: Quickshell.env("MATRIX_LOCK_PREVIEW") === "1"
    // diagnostics: real lock that releases itself after 15s, logs focus/key arrival (never key values)
    readonly property bool testMode: Quickshell.env("MATRIX_LOCK_TEST") === "1"
    Timer {
        running: root.testMode
        interval: 20000
        onTriggered: { console.warn("TEST: auto-release (password did not unlock)"); lock.locked = false; quitSoon.start() }
    }

    // id must differ from LockSurface's `ctx` property: `ctx: ctx` would bind the
    // property to itself (null) — that bug made every keystroke go nowhere.
    LockContext {
        id: lockCtx
        onUnlocked: {
            if (root.testMode) console.warn("TEST: PAM success — unlocking")
            lock.locked = false
            quitSoon.start()
        }
    }
    // give the compositor a moment to process the unlock before exiting
    Timer { id: quitSoon; interval: 300; onTriggered: Qt.quit() }

    IpcHandler {
        target: "lock"
        // true once the compositor has confirmed every screen is covered
        function isLocked(): bool { return lock.secure }
    }

    WlSessionLock {
        id: lock
        locked: !root.preview

        WlSessionLockSurface {
            color: "#000000"
            LockSurface { anchors.fill: parent; ctx: lockCtx; debug: root.testMode }
        }
    }

    FloatingWindow {
        visible: root.preview
        title: "matrix-lock-preview"
        implicitWidth: 1600
        implicitHeight: 900
        color: "#000000"
        LockSurface { anchors.fill: parent; ctx: lockCtx }
    }
}
