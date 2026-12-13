import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

// Audio widget: output + input device pickers with level meters and sliders,
// per-app volume, and quick actions.
//   bar: click = open · right-click = mute output · middle = mute mic · wheel = ±5%
Popover {
    id: panel
    panel: "volume"
    cardWidth: 380

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => n.audio && !n.isSink && !n.isStream
                                                 && !(n.name ?? "").endsWith(".monitor"))
    readonly property var streams: nodes.filter(n => n.audio && n.type === PwNodeType.AudioOutStream)

    // description is the specific one ("Scarlett 2i2 3rd Gen Input 1 Mic/Inst/Line");
    // nickname collides across a device's ports
    function label(n) { return n?.description || n?.nickname || n?.name || "unknown" }
    function appName(n) {
        const p = n?.properties ?? {}
        return p["application.name"] || p["media.name"] || n?.name || "app"
    }

    PwObjectTracker { objects: panel.sinks.concat(panel.sources, panel.streams) }

    PwNodePeakMonitor { id: outPeak; node: panel.sink; enabled: panel.shown }
    PwNodePeakMonitor { id: inPeak; node: panel.source; enabled: panel.shown }

    component Level: Rectangle {
        property real peak: 0
        Layout.fillWidth: true
        implicitHeight: 2
        color: Theme.border
        Rectangle {
            height: parent.height
            width: parent.width * Math.min(1, parent.peak)
            color: parent.peak > 0.9 ? Theme.red : Theme.light
            Behavior on width { NumberAnimation { duration: 60 } }
        }
    }

    component Section: RowLayout {
        id: sec
        property string title
        property var node
        property string icon
        property string mutedIcon
        property real peak
        Layout.fillWidth: true
        spacing: 12
        Icon {
            name: sec.node?.audio?.muted ? sec.mutedIcon : sec.icon
            color: sec.node?.audio?.muted ? Theme.dim : Theme.green
            MouseArea {
                anchors.fill: parent; anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: if (sec.node?.audio) sec.node.audio.muted = !sec.node.audio.muted
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Meter {
                Layout.fillWidth: true
                value: (sec.node?.audio?.volume ?? 0) / 1.5
                onMoved: v => { if (sec.node?.audio) sec.node.audio.volume = v * 1.5 }
            }
            Level { peak: sec.node?.audio?.muted ? 0 : sec.peak }
        }
        HudText {
            text: sec.node?.audio?.muted ? "MUTE" : Math.round((sec.node?.audio?.volume ?? 0) * 100) + "%"
            color: sec.node?.audio?.muted ? Theme.dim : Theme.green
            horizontalAlignment: Text.AlignRight
            Layout.preferredWidth: 40
        }
    }

    component DeviceList: ColumnLayout {
        id: dl
        property var devices: []
        property var current
        property bool isOutput: true
        Layout.fillWidth: true
        spacing: 2
        visible: devices.length > 1
        Repeater {
            model: dl.devices
            delegate: HudRow {
                required property var modelData
                active: modelData === dl.current
                onClicked: {
                    if (dl.isOutput) Pipewire.preferredDefaultAudioSink = modelData
                    else Pipewire.preferredDefaultAudioSource = modelData
                }
                Icon { name: parent.active ? "check" : (dl.isOutput ? "vol" : "mic"); size: 12; color: parent.active ? Theme.green : Theme.dim }
                HudText {
                    text: panel.label(modelData)
                    color: parent.active ? Theme.green : Theme.mid
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }
    }

    // ── output ──
    RowLayout {
        Layout.fillWidth: true
        Caption { text: "// output"; Layout.fillWidth: true }
        HudText { text: panel.sink?.nickname ?? ""; color: Theme.dim; Layout.maximumWidth: 240; elide: Text.ElideRight }
    }
    Section { node: panel.sink; icon: "vol"; mutedIcon: "mute"; peak: outPeak.peak }
    DeviceList { devices: panel.sinks; current: panel.sink; isOutput: true }

    // ── input ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Caption { text: "// input"; Layout.fillWidth: true }
        HudText { text: panel.source?.nickname ?? ""; color: Theme.dim; Layout.maximumWidth: 240; elide: Text.ElideRight }
    }
    Section { node: panel.source; icon: "mic"; mutedIcon: "micoff"; peak: inPeak.peak }
    DeviceList { devices: panel.sources; current: panel.source; isOutput: false }

    // ── apps ──
    Caption { visible: panel.streams.length > 0; text: "// apps"; Layout.topMargin: 4 }
    Repeater {
        model: panel.streams
        delegate: RowLayout {
            id: app
            required property var modelData
            Layout.fillWidth: true
            spacing: 10
            HudText {
                text: panel.appName(app.modelData)
                color: app.modelData.audio?.muted ? Theme.dim : Theme.mid
                Layout.preferredWidth: 110
                elide: Text.ElideRight
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: app.modelData.audio.muted = !app.modelData.audio.muted
                }
            }
            Meter {
                Layout.fillWidth: true
                value: (app.modelData.audio?.volume ?? 0) / 1.5
                onMoved: v => app.modelData.audio.volume = v * 1.5
            }
            HudText {
                text: app.modelData.audio?.muted ? "MUTE" : Math.round((app.modelData.audio?.volume ?? 0) * 100) + "%"
                color: Theme.dim
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 40
            }
        }
    }

    // ── actions ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        HudButton {
            icon: panel.sink?.audio?.muted ? "mute" : "vol"
            label: panel.sink?.audio?.muted ? "Unmute" : "Mute"
            active: panel.sink?.audio?.muted ?? false
            onClicked: if (panel.sink?.audio) panel.sink.audio.muted = !panel.sink.audio.muted
        }
        HudButton {
            icon: panel.source?.audio?.muted ? "micoff" : "mic"
            label: "Mic"
            active: panel.source?.audio?.muted ?? false
            onClicked: if (panel.source?.audio) panel.source.audio.muted = !panel.source.audio.muted
        }
        HudButton {
            label: "100%"
            onClicked: if (panel.sink?.audio) panel.sink.audio.volume = 1.0
        }
        HudButton {
            icon: "gear"
            onClicked: { Ui.openPanel = ""; Ui.run("pavucontrol") }
        }
    }
}
