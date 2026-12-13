import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower

// Session widget: who/uptime, lock · suspend · exit · reboot · power off.
// Reboot / power off ask for a second click within 3s.
Popover {
    id: panel
    panel: "power"
    cardWidth: 360

    property string armed: ""            // action awaiting confirmation
    onShownChanged: armed = ""
    Timer { id: disarm; interval: 3000; onTriggered: panel.armed = "" }

    function act(name, cmd, confirm) {
        if (confirm && armed !== name) { armed = name; disarm.restart(); return }
        Ui.openPanel = ""
        Ui.run(cmd)
    }

    RowLayout {
        spacing: 12
        Layout.fillWidth: true
        Rectangle {
            implicitWidth: 44
            implicitHeight: 44
            color: "transparent"
            border.color: Theme.green
            border.width: 1
            HudText {
                anchors.centerIn: parent
                text: (Quickshell.env("USER") ?? "?").charAt(0).toUpperCase()
                color: Theme.green
                font.pixelSize: 18
                font.bold: true
            }
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            HudText { text: Quickshell.env("USER") ?? ""; color: Theme.green; font.bold: true; font.pixelSize: 14 }
            HudText {
                color: Theme.dim
                text: {
                    const b = UPower.displayDevice
                    let s = "up " + SysStat.uptimeText
                    if (b?.isLaptopBattery) s += " · BAT " + Math.round(b.percentage * 100) + "%"
                    return s
                }
            }
        }
    }

    RowLayout {
        spacing: 8
        Layout.fillWidth: true
        HudButton { icon: "lock"; onClicked: panel.act("lock", "~/.config/quickshell/matrix-lock/lock.sh", false) }
        HudButton { icon: "moon"; onClicked: panel.act("suspend", "systemctl suspend", false) }
        HudButton { label: "EXIT"; onClicked: panel.act("exit", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'", true); active: panel.armed === "exit" }
        HudButton { label: panel.armed === "reboot" ? "SURE?" : "REBOOT"; active: panel.armed === "reboot"; onClicked: panel.act("reboot", "systemctl reboot", true) }
        HudButton { icon: "pwr"; danger: true; label: panel.armed === "off" ? "SURE?" : ""; onClicked: panel.act("off", "systemctl poweroff", true) }
    }
}
