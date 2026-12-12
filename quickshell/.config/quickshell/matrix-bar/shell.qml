// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX BAR — minimal Quickshell bar, phosphor green on black
//  Phase 1: workspaces + clock + battery/volume. Noctalia stays as fallback.
//  Run with: quickshell --config matrix-bar
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    // ── theme ──────────────────────────────────────────────────────────────
    QtObject {
        id: theme
        readonly property color bg:      "#020A04"   // near-black green
        readonly property color bgAlt:   "#0A1F0D"   // card bg
        readonly property color green:   "#00FF41"   // phosphor
        readonly property color greenDim:"#024D15"   // dim phosphor
        readonly property color text:    "#00FF41"
        readonly property color textDim: "#0A8F33"
        readonly property int   height:  30
        readonly property int   spacing: 8
    }

    // ── bar per screen ─────────────────────────────────────────────────────
    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: panel
            required property var modelData

            screen: modelData
            WlrLayershell.layer: WlrLayer.Top
            implicitHeight: theme.height
            color: theme.bg
            anchors { top: true; left: true; right: true }
            // reserve space so hyprland windows (and their glow) don't run under the bar
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: theme.height

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: theme.spacing

                // ── left: launcher + workspaces ──
                Text {
                    text: "▓"
                    color: theme.green
                    font.pixelSize: 14
                    Layout.alignment: Qt.AlignVCenter
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached({"command": "noctalia", "arguments": ["launcher"]})
                    }
                }

                Repeater {
                    model: Hyprland.workspaces

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isActive: Hyprland.focusedWorkspace === modelData

                        implicitWidth: 22
                        implicitHeight: 22
                        radius: 0                       // hard corners
                        color: isActive ? theme.green : "transparent"
                        border.color: theme.greenDim
                        border.width: 1
                        Layout.alignment: Qt.AlignVCenter

                        Text {
                            anchors.centerIn: parent
                            text: modelData.name
                            color: isActive ? theme.bg : theme.textDim
                            font.pixelSize: 11
                            font.bold: isActive
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData.activate()
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // ── center: clock ──
                Text {
                    id: clock
                    Layout.alignment: Qt.AlignVCenter
                    color: theme.text
                    font.pixelSize: 12
                    font.family: "monospace"
                    text: Qt.formatTime(new Date(), "hh:mm")

                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        onTriggered: clock.text = Qt.formatTime(new Date(), "hh:mm")
                    }
                }

                Item { Layout.fillWidth: true }

                // ── right: volume + battery ──
                RowLayout {
                    spacing: 10
                    Layout.alignment: Qt.AlignVCenter

                    // volume (placeholder — pipewire integration in phase 2)
                    Text {
                        text: "🕪"
                        color: theme.textDim
                        font.pixelSize: 12
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // battery
                    Text {
                        id: batt
                        color: theme.textDim
                        font.pixelSize: 12
                        font.family: "monospace"
                        text: "⚡"
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }
        }
    }
}