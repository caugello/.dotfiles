import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

// On-screen display: a HUD strip near the bottom when volume / mic mute /
// brightness change — from keys, the bar, or any app. Fades after 1.5s.
Scope {
    id: osd

    readonly property var sinkAudio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var sourceAudio: Pipewire.defaultAudioSource?.audio ?? null
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }

    // ignore the burst of change signals while pipewire binds at startup / on device switch
    property bool armed: false
    Timer { running: true; interval: 1500; onTriggered: osd.armed = true }
    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() { osd.armed = false; rearm.restart() }
    }
    Timer { id: rearm; interval: 800; onTriggered: osd.armed = true }

    function show(kind, value, muted) {
        if (!armed || Ui.openPanel === "volume" && kind !== "brightness") return
        Ui.osd(kind, value, muted)
        hide.restart()
    }

    Connections {
        target: osd.sinkAudio
        function onVolumeChanged() { osd.show("volume", osd.sinkAudio.volume, osd.sinkAudio.muted) }
        function onMutedChanged() { osd.show("volume", osd.sinkAudio.volume, osd.sinkAudio.muted) }
    }
    Connections {
        target: osd.sourceAudio
        function onMutedChanged() { osd.show("mic", osd.sourceAudio.volume, osd.sourceAudio.muted) }
    }

    // brightness: set + read back in one go
    Connections {
        target: Ui
        function onBrightnessStep(step) {
            // relative steps use the same exponential curve + floor as the old keybinds
            const rel = /[+-]$/.test(step)
            bright.command = ["brightnessctl", "-m", "-c", "backlight", "-n2"].concat(rel ? ["-e4"] : []).concat(["set", step])
            bright.running = true
        }
    }
    Process {
        id: bright
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")        // name,class,raw,pct%,max
                if (f.length >= 4) osd.show("brightness", parseInt(f[3]) / 100, false)
            }
        }
    }

    Timer { id: hide; interval: 1500; onTriggered: Ui.osdKind = "" }

    PanelWindow {
        id: win
        visible: Ui.osdKind !== "" || fade.running
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "matrix-bar-osd"
        exclusionMode: ExclusionMode.Ignore
        anchors { bottom: true }
        margins { bottom: 96 }
        implicitWidth: 340
        implicitHeight: 52
        color: "transparent"
        mask: Region {}                                    // click-through

        HudFrame {
            id: card
            anchors.fill: parent
            color: Theme.panelBg
            opacity: Ui.osdKind !== "" ? 1 : 0
            Behavior on opacity { NumberAnimation { id: fade; duration: 220 } }

            readonly property bool over: Ui.osdKind === "volume" && Ui.osdValue > 1.0

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 14
                Icon {
                    size: 20
                    name: Ui.osdKind === "brightness" ? "sun"
                        : Ui.osdKind === "mic" ? (Ui.osdMuted ? "micoff" : "mic")
                        : Ui.osdMuted ? "mute" : "vol"
                    color: Ui.osdMuted ? (Ui.osdKind === "mic" ? Theme.red : Theme.dim) : Theme.green
                }
                Meter {
                    Layout.fillWidth: true
                    interactive: false
                    value: Ui.osdMuted ? 0 : Math.min(1, Ui.osdValue)
                    Behavior on value { NumberAnimation { duration: 90 } }
                }
                HudText {
                    Layout.preferredWidth: 52
                    horizontalAlignment: Text.AlignRight
                    text: Ui.osdMuted ? "MUTE" : Math.round(Ui.osdValue * 100) + "%"
                    color: Ui.osdMuted ? Theme.dim : card.over ? Theme.red : Theme.green
                    font.bold: true
                }
            }
        }
    }
}
