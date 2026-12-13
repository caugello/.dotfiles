import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

// Privacy widget: which apps hold the mic / camera / screen, plus quick mic mute.
Popover {
    id: panel
    panel: "privacy"
    cardWidth: 340

    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null

    component Section: ColumnLayout {
        id: sec
        property string icon
        property string title
        property bool on
        property var apps: []
        Layout.fillWidth: true
        spacing: 4
        RowLayout {
            spacing: 10
            Icon { name: sec.icon; color: sec.on ? Theme.red : Theme.dim }
            HudText { text: sec.title; color: sec.on ? Theme.red : Theme.dim; font.bold: sec.on; Layout.fillWidth: true }
            HudText { text: sec.on ? "IN USE" : "idle"; color: sec.on ? Theme.red : Theme.border; font.pixelSize: 10; font.letterSpacing: 2 }
        }
        Repeater {
            model: sec.apps
            delegate: HudText {
                required property var modelData
                text: "  › " + modelData
                color: Theme.mid
                Layout.leftMargin: 16
            }
        }
    }

    Caption { text: "// privacy" }
    Section { icon: "mic"; title: "Microphone"; on: Privacy.micActive; apps: Privacy.micApps }
    Section { icon: "cam"; title: "Camera"; on: Privacy.camActive; apps: Privacy.camApps }
    Section { icon: "screen"; title: "Screen sharing"; on: Privacy.screenActive; apps: Privacy.screenApps }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        HudButton {
            icon: panel.mic?.muted ? "micoff" : "mic"
            label: panel.mic?.muted ? "Mic muted" : "Mute mic"
            active: panel.mic?.muted ?? false
            onClicked: if (panel.mic) panel.mic.muted = !panel.mic.muted
        }
    }
}
