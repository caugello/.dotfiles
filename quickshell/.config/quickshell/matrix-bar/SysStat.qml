pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Polled system stats from scripts/sysstat.sh (one JSON line / 2s).
Singleton {
    id: stat

    property int cpu: 0
    property int mem: 0
    property int temp: 0
    property real rx: 0          // bytes/s
    property real tx: 0
    property string net: ""      // "wifi" | "ethernet" | ""
    property string conn: ""     // connection name (SSID)
    property int uptime: 0       // seconds

    readonly property string uptimeText: {
        const h = Math.floor(uptime / 3600), m = Math.floor(uptime % 3600 / 60)
        return h > 0 ? h + "h" + String(m).padStart(2, "0") : m + "m"
    }

    function rate(bps) {
        if (bps >= 1048576) return (bps / 1048576).toFixed(1) + " MB/s"
        if (bps >= 1024) return Math.round(bps / 1024) + " KB/s"
        return Math.round(bps) + " B/s"
    }

    Process {
        id: proc
        running: true
        command: ["bash", Quickshell.shellPath("scripts/sysstat.sh")]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const o = JSON.parse(line)
                    stat.cpu = o.cpu; stat.mem = o.mem; stat.temp = o.temp
                    stat.rx = o.rx; stat.tx = o.tx
                    stat.net = o.net; stat.conn = o.conn; stat.uptime = o.up
                } catch (e) {}
            }
        }
        onExited: restart.start()
    }
    Timer { id: restart; interval: 5000; onTriggered: proc.running = true }
}
