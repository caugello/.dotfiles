import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Power widget: battery state + time left, screen brightness, caffeine
// (idle inhibit), night light (wlsunset on your config coordinates),
// power profile — auto-drops to Saver below 20% on battery.
//   bar: click = open · wheel = brightness
Popover {
    id: panel
    panel: "battery"
    cardWidth: 360

    readonly property var battery: UPower.displayDevice
    readonly property int pct: Math.round((battery?.percentage ?? 1) * 100)
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
                                  || battery?.state === UPowerDeviceState.PendingCharge

    property real brightness: -1         // 0..1, -1 = no backlight
    property bool nightLight: false

    function duration(secs) {
        const h = Math.floor(secs / 3600), m = Math.floor(secs % 3600 / 60)
        return h > 0 ? h + "h" + String(m).padStart(2, "0") : m + " min"
    }
    function setBrightness(v) {
        brightness = v
        Ui.run("brightnessctl -q -c backlight set " + Math.max(1, Math.round(v * 100)) + "%")
    }

    onShownChanged: if (shown) probe.running = true

    Process {
        id: probe
        command: ["bash", "-c", "brightnessctl -m -c backlight info 2>/dev/null | cut -d, -f4; pgrep -x wlsunset >/dev/null && echo NL"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")
                panel.brightness = l[0] && l[0].endsWith("%") ? parseInt(l[0]) / 100 : -1
                panel.nightLight = l.includes("NL")
            }
        }
    }

    // ── battery ──
    Caption { text: "// power" }
    RowLayout {
        spacing: 14
        visible: panel.battery?.isLaptopBattery ?? false
        HudText {
            text: panel.pct + "%"
            color: panel.pct <= 15 && !panel.charging ? Theme.red : Theme.green
            font.pixelSize: 34
            font.bold: true
            layer.enabled: true
            layer.effect: Glow { shadowOpacity: 0.55; tint: panel.pct <= 15 && !panel.charging ? Theme.red : Theme.green }
        }
        ColumnLayout {
            spacing: 0
            HudText {
                color: Theme.light
                text: {
                    switch (panel.battery?.state) {
                    case UPowerDeviceState.Charging: return "Charging"
                    case UPowerDeviceState.Discharging: return "On battery"
                    case UPowerDeviceState.FullyCharged: return "Full"
                    case UPowerDeviceState.PendingCharge: return "Plugged in"
                    default: return "Unknown"
                    }
                }
            }
            HudText {
                color: Theme.dim
                text: {
                    const tte = panel.battery?.timeToEmpty ?? 0, ttf = panel.battery?.timeToFull ?? 0
                    if (tte > 0) return panel.duration(tte) + " left"
                    if (ttf > 0) return panel.duration(ttf) + " to full"
                    return ""
                }
            }
        }
    }
    Meter {
        visible: panel.battery?.isLaptopBattery ?? false
        Layout.fillWidth: true
        interactive: false
        value: panel.pct / 100
    }

    // ── brightness ──
    RowLayout {
        visible: panel.brightness >= 0
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 12
        Icon { name: "sun" }
        Meter { Layout.fillWidth: true; value: panel.brightness; onMoved: v => panel.setBrightness(v) }
        HudText { text: Math.round(panel.brightness * 100) + "%"; color: Theme.green; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: 40 }
    }

    // ── toggles ──
    GridLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        columns: 2
        columnSpacing: 8
        rowSpacing: 8
        Tile {
            icon: "coffee"
            title: "Caffeine"
            status: Ui.caffeine ? "Staying awake" : "Off"
            on: Ui.caffeine
            onClicked: Ui.caffeine = !Ui.caffeine
        }
        Tile {
            icon: "moon"
            title: "Night light"
            status: panel.nightLight ? (Config.weather ? "Sunset schedule" : "On") : "Off"
            on: panel.nightLight
            onClicked: {
                if (panel.nightLight) Ui.run("pkill -x wlsunset")
                else {
                    const w = Config.weather
                    Ui.run(w ? `wlsunset -l ${Number(w.latitude)} -L ${Number(w.longitude)}` : "wlsunset -S 00:00 -s 23:59 -t 3800")
                }
                panel.nightLight = !panel.nightLight
            }
        }
    }

    // ── profile ──
    Caption { text: "// power profile"; Layout.topMargin: 4 }
    Segmented {
        options: [
            { label: "Saver",    active: PowerProfiles.profile === PowerProfile.PowerSaver,  onPick: () => PowerProfiles.profile = PowerProfile.PowerSaver },
            { label: "Balanced", active: PowerProfiles.profile === PowerProfile.Balanced,    onPick: () => PowerProfiles.profile = PowerProfile.Balanced },
            { label: "Perf",     active: PowerProfiles.profile === PowerProfile.Performance, onPick: () => PowerProfiles.profile = PowerProfile.Performance },
        ]
    }
    HudText {
        visible: panel.battery?.isLaptopBattery ?? false
        text: "auto: Saver below 20% on battery"
        color: Theme.dim
        font.pixelSize: 10
    }
}
