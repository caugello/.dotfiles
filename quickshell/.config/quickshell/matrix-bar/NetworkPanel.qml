import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Network widget (nmcli): current link + IP + rates, Wi-Fi list with
// one-click connect (password prompt for new secured networks), radio toggle.
//   bar: click = open · right-click = Wi-Fi radio on/off
Popover {
    id: panel
    panel: "network"
    cardWidth: 380

    property bool radio: true
    property var networks: []          // [{ ssid, signal, secure, inUse, known }]
    property var known: []
    property string ip: ""
    property string iface: ""
    property string busy: ""            // ssid being connected
    property string askFor: ""          // ssid needing a password
    property string error: ""

    // cached list first (instant); a rescan runs in the background and the
    // list refreshes again once it lands
    function refresh(rescan) {
        info.running = true
        list.running = true
        if (rescan) { scanning = true; Ui.run("nmcli dev wifi rescan"); afterScan.restart() }
    }
    property bool scanning: false
    Timer { id: afterScan; interval: 4000; onTriggered: { panel.scanning = false; list.running = true } }
    function connect(net, password) {
        error = ""
        busy = net.ssid
        if (net.known) conn.command = ["nmcli", "con", "up", "id", net.ssid]
        else if (password) conn.command = ["nmcli", "dev", "wifi", "connect", net.ssid, "password", password]
        else conn.command = ["nmcli", "dev", "wifi", "connect", net.ssid]
        conn.running = true
    }
    function signalBars(s) { return s >= 75 ? "▂▄▆█" : s >= 50 ? "▂▄▆_" : s >= 25 ? "▂▄__" : "▂___" }

    onShownChanged: if (shown) { askFor = ""; error = ""; refresh(true) }

    Timer { interval: 8000; running: panel.shown; repeat: true; onTriggered: panel.refresh(false) }

    Process {
        id: info
        command: ["bash", "-c", "nmcli radio wifi; nmcli -t -f NAME,TYPE con show; d=$(nmcli -t -f DEVICE,STATE dev | awk -F: '$2==\"connected\"{print $1; exit}'); echo \"IFACE:$d\"; [ -n \"$d\" ] && nmcli -g IP4.ADDRESS dev show \"$d\" | head -1 | sed 's/^/IP:/'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                panel.radio = lines[0] === "enabled"
                const k = []
                for (const l of lines.slice(1)) {
                    if (l.startsWith("IFACE:")) panel.iface = l.slice(6)
                    else if (l.startsWith("IP:")) panel.ip = l.slice(3)
                    else if (l.endsWith(":802-11-wireless")) k.push(l.slice(0, -16))
                }
                panel.known = k
            }
        }
    }
    Process {
        id: list
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}
                const out = []
                for (const l of text.trim().split("\n")) {
                    // IN-USE:SSID:SIGNAL:SECURITY (ssid colons escaped as \:)
                    const f = l.replace(/\\:/g, "\u0001").split(":").map(x => x.replace(/\u0001/g, ":"))
                    if (f.length < 4 || !f[1] || seen[f[1]]) continue
                    seen[f[1]] = true
                    out.push({ ssid: f[1], signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--",
                               inUse: f[0] === "*", known: panel.known.includes(f[1]) })
                }
                out.sort((a, b) => (b.inUse - a.inUse) || (b.known - a.known) || (b.signal - a.signal))
                panel.networks = out.slice(0, 10)
            }
        }
    }
    Process {
        id: conn
        stderr: StdioCollector { id: connErr }
        onExited: code => {
            if (code !== 0) panel.error = (connErr.text.trim().split("\n").pop() || "connection failed").replace(/^Error: /, "")
            panel.busy = ""
            panel.askFor = ""
            panel.refresh(false)
        }
    }

    // ── header ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Icon { name: SysStat.net === "ethernet" ? "eth" : "wifi"; size: 22; color: SysStat.net ? Theme.green : Theme.dim }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            HudText {
                text: SysStat.conn || (panel.radio ? "Not connected" : "Wi-Fi off")
                color: SysStat.conn ? Theme.green : Theme.dim
                font.bold: true
                font.pixelSize: 14
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            HudText {
                text: [panel.iface, panel.ip].filter(x => x).join(" · ") || "—"
                color: Theme.dim
            }
        }
        HudButton {
            Layout.fillWidth: false
            icon: "copy"
            available: panel.ip !== ""
            onClicked: Ui.run("printf %s " + JSON.stringify(panel.ip.split("/")[0]) + " | wl-copy")
        }
    }
    RowLayout {
        Layout.fillWidth: true
        HudText { text: "↓ " + SysStat.rate(SysStat.rx); Layout.fillWidth: true }
        HudText { text: "↑ " + SysStat.rate(SysStat.tx); Layout.fillWidth: true }
    }

    // ── networks ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Caption { text: "// wi-fi"; Layout.fillWidth: true }
        HudText {
            text: panel.scanning ? "scanning…" : "rescan"
            visible: panel.radio
            color: rescanMouse.containsMouse ? Theme.green : Theme.dim
            MouseArea { id: rescanMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: panel.refresh(true) }
        }
    }
    HudText { visible: !panel.radio; text: "Wi-Fi radio is off"; color: Theme.dim }
    Repeater {
        model: panel.radio ? panel.networks : []
        delegate: ColumnLayout {
            id: net
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            HudRow {
                active: net.modelData.inUse
                onClicked: {
                    if (net.modelData.inUse) return
                    if (net.modelData.secure && !net.modelData.known) panel.askFor = panel.askFor === net.modelData.ssid ? "" : net.modelData.ssid
                    else panel.connect(net.modelData)
                }
                HudText { text: panel.signalBars(net.modelData.signal); color: net.modelData.inUse ? Theme.green : Theme.dim; font.pixelSize: 10 }
                HudText {
                    text: net.modelData.ssid
                    color: net.modelData.inUse ? Theme.green : Theme.mid
                    font.bold: net.modelData.inUse
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                HudText {
                    text: panel.busy === net.modelData.ssid ? "connecting…"
                        : net.modelData.inUse ? "connected"
                        : net.modelData.known ? "saved" : ""
                    color: Theme.dim
                }
                Icon { visible: net.modelData.secure; name: "lock"; size: 12; color: Theme.dim }
            }
            // password prompt for new secured networks
            RowLayout {
                visible: panel.askFor === net.modelData.ssid
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    color: "transparent"
                    border.color: pw.activeFocus ? Theme.green : Theme.border
                    border.width: 1
                    TextInput {
                        id: pw
                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.green
                        selectionColor: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        clip: true
                        focus: visible
                        onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                        onAccepted: if (text) panel.connect(net.modelData, text)
                        Keys.onEscapePressed: panel.askFor = ""
                    }
                    HudText { visible: pw.text === ""; anchors.fill: parent; anchors.margins: 8; text: "password"; color: Theme.dim }
                }
                HudButton { Layout.fillWidth: false; label: "Join"; available: pw.text !== ""; onClicked: panel.connect(net.modelData, pw.text) }
            }
        }
    }
    HudText {
        visible: panel.error !== ""
        text: "✕ " + panel.error
        color: Theme.red
        Layout.fillWidth: true
        wrapMode: Text.Wrap
    }

    // ── actions ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        HudButton {
            icon: "wifi"
            label: panel.radio ? "Wi-Fi on" : "Wi-Fi off"
            active: panel.radio
            onClicked: { Ui.run("nmcli radio wifi " + (panel.radio ? "off" : "on")); panel.radio = !panel.radio; refreshLater.start() }
        }
        HudButton {
            label: "Disconnect"
            available: panel.iface !== ""
            onClicked: { Ui.run("nmcli dev disconnect " + panel.iface); refreshLater.start() }
        }
        HudButton {
            icon: "gear"
            Layout.fillWidth: false
            onClicked: { Ui.openPanel = ""; Ui.run("nm-connection-editor") }
        }
    }
    Timer { id: refreshLater; interval: 1500; onTriggered: panel.refresh(false) }
}
