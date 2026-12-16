// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX BAR — floating HUD bar, per-item widgets, notification daemon/toasts.
//  Design: "Quickshell bars + widgets" artboard (Matrix Hyprland desktop mockup).
//  Run with: quickshell -d --config matrix-bar
//  IPC:      qs -c matrix-bar ipc call matrix-bar toggle <panel>
//              panels: window clock media system volume bluetooth network battery power notifs privacy
//            qs -c matrix-bar ipc call matrix-bar clipboard            (SUPER+C)
//            qs -c matrix-bar ipc call matrix-bar glitch | dnd | caffeine
//            qs -c matrix-bar ipc call matrix-bar brightness 5%+   (shows the OSD)
//  Private settings: ~/.config/matrix/config.json (see config.example.json)
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower

ShellRoot {
    id: root

    // start the notification daemon with the shell
    Component.onCompleted: Notifs.unread

    IpcHandler {
        target: "matrix-bar"
        function toggle(panel: string): void {
            const scr = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name)
            Ui.toggle(panel, scr, -1)
        }
        function close(): void { Ui.openPanel = "" }
        function glitch(): void { Ui.glitchLogo() }
        function dnd(): void { Notifs.dnd = !Notifs.dnd }
        function caffeine(): void { Ui.caffeine = !Ui.caffeine }
        // explicit setters + state, for matrix-agent's set_modes tool
        function setDnd(on: bool): void { Notifs.dnd = on }
        function setCaffeine(on: bool): void { Ui.caffeine = on }
        function modes(): string { return JSON.stringify({ dnd: Notifs.dnd, caffeine: Ui.caffeine }) }
        // close one notification by id: Quickshell's server has no D-Bus
        // CloseNotification, so senders withdraw through here (idle-warn.sh)
        function withdraw(id: int): bool {
            const n = Notifs.list.find(x => x.id === id)
            if (n) n.dismiss()
            return !!n
        }
        function brightness(step: string): void { Ui.brightnessStep(step) }
        // centred on the focused screen (keyboard-driven popover)
        function clipboard(): void {
            const scr = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            Ui.toggle("clipboard", scr, scr.width / 2)
        }
    }

    // smart power: drop to Saver below 20% on battery, restore when plugged in
    QtObject {
        id: autoSaver
        property var previous: null
        readonly property var bat: UPower.displayDevice
        readonly property bool low: (bat?.isLaptopBattery ?? false)
                                    && bat.state === UPowerDeviceState.Discharging
                                    && bat.percentage < 0.20
        onLowChanged: {
            if (low && PowerProfiles.profile !== PowerProfile.PowerSaver) {
                previous = PowerProfiles.profile
                PowerProfiles.profile = PowerProfile.PowerSaver
            } else if (!low && previous !== null && bat?.state !== UPowerDeviceState.Discharging) {
                PowerProfiles.profile = previous
                previous = null
            }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Bar {}
    }

    Toasts {}
    Osd {}
    PolkitDialog {}

    WindowPanel {}
    ClockPanel {}
    MediaPanel {}
    SystemPanel {}
    AudioPanel {}
    BluetoothPanel {}
    NetworkPanel {}
    PowerPanel {}
    SessionPanel {}
    NotifPanel {}
    TrayMenu {}
    ClipboardPanel {}
    PrivacyPanel {}
}
