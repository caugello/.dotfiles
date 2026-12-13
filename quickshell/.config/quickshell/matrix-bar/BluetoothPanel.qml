import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

// Bluetooth widget: power + scan, paired devices (connect/disconnect/forget,
// battery), discovered devices (pair + trust + connect in one click).
//   bar: click = open · right-click = adapter power on/off
Popover {
    id: panel
    panel: "bluetooth"
    cardWidth: 360

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: adapter?.devices?.values ?? []
    readonly property var paired: devices.filter(d => d.paired || d.bonded)
                                         .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var discovered: devices.filter(d => !(d.paired || d.bonded) && d.name && d.name !== d.address)
                                             .slice(0, 6)

    // stop scanning when the widget closes
    onShownChanged: if (!shown && adapter?.discovering) adapter.discovering = false

    component Device: HudRow {
        id: dev
        required property var modelData
        readonly property bool busy: modelData.state === BluetoothDeviceState.Connecting
                                  || modelData.state === BluetoothDeviceState.Disconnecting
                                  || modelData.pairing
        active: modelData.connected
        onClicked: {
            const d = modelData
            if (d.connected) d.disconnect()
            else if (d.paired || d.bonded) d.connect()
            else { d.trusted = true; d.pair() }
        }
        Icon { name: "bt"; size: 12; color: dev.modelData.connected ? Theme.green : Theme.dim }
        HudText {
            text: dev.modelData.name
            color: dev.modelData.connected ? Theme.green : Theme.mid
            font.bold: dev.modelData.connected
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        HudText {
            visible: dev.modelData.batteryAvailable
            text: Math.round(dev.modelData.battery * 100) + "%"
            color: dev.modelData.battery < 0.2 ? Theme.red : Theme.mid
        }
        HudText {
            text: dev.busy ? "…" : dev.modelData.connected ? "connected" : (dev.modelData.paired || dev.modelData.bonded) ? "" : "pair"
            color: Theme.dim
        }
        Icon {
            visible: (dev.modelData.paired || dev.modelData.bonded) && !dev.modelData.connected
            name: "x"; size: 12
            color: forgetMouse.containsMouse ? Theme.red : Theme.border
            MouseArea {
                id: forgetMouse
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dev.modelData.forget()
            }
        }
    }

    // ── header ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Icon { name: "bt"; size: 22; color: panel.adapter?.enabled ? Theme.green : Theme.dim }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            HudText {
                text: !panel.adapter ? "No adapter" : panel.adapter.enabled ? (panel.adapter.name || "Bluetooth") : "Bluetooth off"
                color: panel.adapter?.enabled ? Theme.green : Theme.dim
                font.bold: true
                font.pixelSize: 14
            }
            HudText {
                text: {
                    const c = panel.paired.filter(d => d.connected).length
                    return c > 0 ? c + " connected" : panel.paired.length + " paired"
                }
                color: Theme.dim
            }
        }
    }

    // ── paired ──
    Caption { visible: panel.adapter?.enabled ?? false; text: "// devices"; Layout.topMargin: 4 }
    HudText { visible: (panel.adapter?.enabled ?? false) && panel.paired.length === 0; text: "No paired devices — scan to add one"; color: Theme.dim }
    Repeater {
        model: panel.adapter?.enabled ? panel.paired : []
        delegate: Device {}
    }

    // ── discovered ──
    RowLayout {
        visible: panel.adapter?.discovering ?? false
        Layout.fillWidth: true
        Layout.topMargin: 4
        Caption { text: "// nearby"; Layout.fillWidth: true }
        HudText {
            property int dots: 1
            text: "scanning" + ".".repeat(dots)
            color: Theme.dim
            Timer { interval: 500; running: parent.visible; repeat: true; onTriggered: parent.dots = parent.dots % 3 + 1 }
        }
    }
    Repeater {
        model: panel.adapter?.discovering ? panel.discovered : []
        delegate: Device {}
    }

    // ── actions ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        HudButton {
            icon: "pwr"
            label: panel.adapter?.enabled ? "On" : "Off"
            active: panel.adapter?.enabled ?? false
            available: panel.adapter !== null
            onClicked: panel.adapter.enabled = !panel.adapter.enabled
        }
        HudButton {
            icon: "scan"
            label: panel.adapter?.discovering ? "Stop" : "Scan"
            active: panel.adapter?.discovering ?? false
            available: panel.adapter?.enabled ?? false
            onClicked: panel.adapter.discovering = !panel.adapter.discovering
        }
        HudButton {
            icon: "gear"
            Layout.fillWidth: false
            onClicked: { Ui.openPanel = ""; Ui.run("blueman-manager") }
        }
    }
}
