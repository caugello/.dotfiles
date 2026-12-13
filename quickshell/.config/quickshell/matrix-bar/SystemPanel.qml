import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// System widget (design "// system"): CPU / RAM / temp rings, network, load,
// uptime, top processes with one-click terminate, power profile.
Popover {
    id: panel
    panel: "system"
    cardWidth: 420

    property var procs: []       // [{ pid, name, cpu, mem }]
    property string load: ""

    Process {
        id: ps
        command: ["bash", "-c", "cut -d' ' -f1-3 /proc/loadavg; ps -eo pid=,comm=,%cpu=,%mem= --sort=-%cpu | head -6"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                panel.load = lines[0]
                panel.procs = lines.slice(1).map(l => {
                    const f = l.trim().split(/\s+/)
                    return { pid: f[0], name: f.slice(1, -2).join(" "), cpu: f[f.length - 2], mem: f[f.length - 1] }
                })
            }
        }
    }
    Timer { interval: 2000; running: panel.shown; repeat: true; triggeredOnStart: true; onTriggered: ps.running = true }

    Caption { text: "// system" }
    RowLayout {
        Layout.fillWidth: true
        Ring { value: SysStat.cpu / 100; label: "CPU"; Layout.alignment: Qt.AlignHCenter; Layout.fillWidth: true }
        Ring { value: SysStat.mem / 100; label: "RAM"; Layout.alignment: Qt.AlignHCenter; Layout.fillWidth: true }
        Ring {
            value: SysStat.temp / 100
            text: SysStat.temp + "°"
            label: "TEMP"
            tint: SysStat.temp >= 85 ? Theme.red : Theme.green
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
        }
    }
    RowLayout {
        Layout.fillWidth: true
        HudText { text: "↓ " + SysStat.rate(SysStat.rx) }
        Item { Layout.fillWidth: true }
        HudText { text: "↑ " + SysStat.rate(SysStat.tx) }
        Item { Layout.fillWidth: true }
        HudText { text: "load " + panel.load }
        Item { Layout.fillWidth: true }
        HudText { text: "up " + SysStat.uptimeText }
    }

    // ── processes ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Caption { text: "// top processes"; Layout.fillWidth: true }
        Caption { text: "cpu%"; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
        Caption { text: "mem%"; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
        Item { implicitWidth: 20 }
    }
    Repeater {
        model: panel.procs
        delegate: HudRow {
            id: proc
            required property var modelData
            clickable: false
            HudText { text: proc.modelData.pid; color: Theme.dim; Layout.preferredWidth: 56 }
            HudText { text: proc.modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
            HudText {
                text: proc.modelData.cpu
                color: parseFloat(proc.modelData.cpu) > 50 ? Theme.red : Theme.green
                Layout.preferredWidth: 44
                horizontalAlignment: Text.AlignRight
            }
            HudText { text: proc.modelData.mem; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
            Icon {
                name: "x"; size: 12
                color: killMouse.containsMouse ? Theme.red : Theme.border
                MouseArea {
                    id: killMouse
                    anchors.fill: parent; anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Ui.run("kill " + parseInt(proc.modelData.pid)); ps.running = true }
                }
            }
        }
    }

    // ── actions ──
    Caption { text: "// power profile"; Layout.topMargin: 4 }
    Segmented {
        options: [
            { label: "Saver",    active: PowerProfiles.profile === PowerProfile.PowerSaver,  onPick: () => PowerProfiles.profile = PowerProfile.PowerSaver },
            { label: "Balanced", active: PowerProfiles.profile === PowerProfile.Balanced,    onPick: () => PowerProfiles.profile = PowerProfile.Balanced },
            { label: "Perf",     active: PowerProfiles.profile === PowerProfile.Performance, onPick: () => PowerProfiles.profile = PowerProfile.Performance },
        ]
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        HudButton { icon: "term"; label: "top"; onClicked: { Ui.openPanel = ""; Ui.run("kitty -e top") } }
        HudButton {
            icon: "copy"
            label: "Copy stats"
            onClicked: Ui.run("printf %s " + JSON.stringify(`cpu ${SysStat.cpu}% · ram ${SysStat.mem}% · ${SysStat.temp}°C · load ${panel.load} · up ${SysStat.uptimeText}`) + " | wl-copy")
        }
    }
}
