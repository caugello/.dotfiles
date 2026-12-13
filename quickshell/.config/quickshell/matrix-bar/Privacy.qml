pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Who is using the mic, camera or screen right now.
//   mic     Pipewire "Stream/Input/Audio" nodes (app capture streams), minus
//           Quickshell's own peak meters and the Scarlett's internal splitters
//   camera  processes holding /dev/video* (V4L2 apps) + pipewire video consumers
//   screen  a screencast source node (xdg-desktop-portal-hyprland) + its consumers
Singleton {
    id: priv

    readonly property var nodes: Pipewire.nodes.values
    // stream/video nodes are few; track them so `properties` is populated
    PwObjectTracker { objects: priv.nodes.filter(n => n.isStream || n.type === PwNodeType.VideoSource) }

    function cls(n) { return n?.properties?.["media.class"] ?? "" }
    function app(n) {
        const p = n?.properties ?? {}
        return p["application.name"] || p["application.process.binary"] || n?.description || n?.name || "unknown"
    }
    function self(n) { return n?.name === "quickshell" || app(n).startsWith("Quickshell") }
    function uniq(a) { return a.filter((x, i) => a.indexOf(x) === i) }

    readonly property var micApps: uniq(nodes.filter(n => cls(n) === "Stream/Input/Audio" && !self(n)).map(app))

    readonly property var screenSources: nodes.filter(n => cls(n) === "Video/Source"
        && !/^(v4l2_|libcamera)/.test(n.name ?? ""))
    readonly property var videoConsumers: uniq(nodes.filter(n => cls(n) === "Stream/Input/Video" && !self(n)).map(app))
    readonly property bool screenActive: screenSources.length > 0
    readonly property var screenApps: screenActive ? videoConsumers : []

    // camera: polled (cheap: one fuser + ps every 3s)
    property var camProcs: []
    readonly property var camApps: {
        const direct = camProcs.filter(p => p !== "pipewire" && p !== "wireplumber")
        const viaPw = camProcs.length > 0 && !screenActive ? videoConsumers : []
        return uniq(direct.concat(viaPw))
    }
    readonly property bool camActive: camProcs.length > 0

    readonly property bool micActive: micApps.length > 0
    readonly property bool active: micActive || camActive || screenActive

    Process {
        id: camCheck
        command: ["bash", "-c", "p=$(fuser /dev/video* 2>/dev/null); [ -n \"$p\" ] && ps -o comm= -p \"$(echo $p | tr -s ' ' ',')\" | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: priv.camProcs = text.split("\n").map(s => s.trim()).filter(s => s)
        }
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: camCheck.running = true }
}
