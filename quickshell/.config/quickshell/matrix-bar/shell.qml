// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX BAR — quickshell shell: bar + popovers (volume/battery/media/power)
//  Phosphor green on black. Replaces noctalia's bar incrementally.
//  Run with: quickshell -d --config matrix-bar
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

ShellRoot {
    id: root

    // ── theme ──────────────────────────────────────────────────────────────
    QtObject {
        id: theme
        readonly property color bg:       "#020A04"
        readonly property color bgCard:   "#022D0D"   // matches reference widget cards
        readonly property color green:    "#00FF41"
        readonly property color greenDim: "#024D15"
        readonly property color greenMid: "#0A8F33"
        readonly property color text:     "#00FF41"
        readonly property color textDim:  "#0A8F33"
        readonly property color red:      "#FF3B30"
        readonly property color yellow:   "#FFD60A"
        readonly property int   barHeight: 30
        readonly property int   spacing:  8
        readonly property string font:    "Source Code Pro"
    }

    // ── services ───────────────────────────────────────────────────────────
    // bind the default sink so .audio.volume/.muted become usable
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    readonly property var battery: UPower.displayDevice

    // currently-playing mpris player (first with a track)
    readonly property var media: {
        const players = Mpris.players ?? []
        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return players[i]
        }
        return players.length > 0 ? players[0] : null
    }

    // ── state ──────────────────────────────────────────────────────────────
    property string openPanel: ""   // "", "volume", "battery", "media", "power"

    function togglePanel(name) {
        root.openPanel = (root.openPanel === name) ? "" : name
    }


    // ── bar ────────────────────────────────────────────────────────────────
    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: panel
            required property var modelData

            screen: modelData
            WlrLayershell.layer: WlrLayer.Top
            implicitHeight: theme.barHeight
            color: theme.bg
            anchors { top: true; left: true; right: true }
            // reserve space so hyprland windows (and their glow) don't run under the bar
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: theme.barHeight

            // 2px phosphor accent line at bar bottom (reference motif)
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: theme.green
                opacity: 0.6
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: theme.spacing

                // ── left: launcher glyph + workspaces ──
                Text {
                    text: "▓"
                    color: theme.green
                    font.pixelSize: 13
                    font.family: theme.font
                    Layout.alignment: Qt.AlignVCenter
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached({"command": "wofi", "arguments": ["--show", "drun"]})
                    }
                }

                Repeater {
                    model: Hyprland.workspaces

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isActive: Hyprland.focusedWorkspace?.id === modelData?.id

                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 0
                        color: isActive ? theme.green : "transparent"
                        border.color: isActive ? theme.green : theme.greenDim
                        border.width: 1
                        Layout.alignment: Qt.AlignVCenter

                        Text {
                            anchors.centerIn: parent
                            text: modelData?.name ?? "?"
                            color: isActive ? theme.bg : theme.textDim
                            font.pixelSize: 10
                            font.family: theme.font
                            font.bold: isActive
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData?.activate()
                        }
                    }
                }

                // active window title (dim, elided)
                Text {
                    text: Hyprland.activeToplevel?.title ?? ""
                    color: theme.textDim
                    font.pixelSize: 10
                    font.family: theme.font
                    Layout.alignment: Qt.AlignVCenter
                    Layout.maximumWidth: 300
                    elide: Text.ElideRight
                    opacity: 0.7
                }

                Item { Layout.fillWidth: true }

                // ── center: clock ──
                Text {
                    id: clock
                    Layout.alignment: Qt.AlignVCenter
                    color: theme.text
                    font.pixelSize: 12
                    font.family: theme.font
                    text: Qt.formatTime(new Date(), "hh:mm")

                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        onTriggered: clock.text = Qt.formatTime(new Date(), "hh:mm")
                    }
                }

                Item { Layout.fillWidth: true }

                // ── right: media / volume / battery / power ──
                RowLayout {
                    spacing: 12
                    Layout.alignment: Qt.AlignVCenter

                    // media (only when something is playing)
                    Text {
                        visible: root.media !== null
                        text: root.media?.trackArtists ? "♪ " + root.media.trackArtists : "♪"
                        color: theme.textDim
                        font.pixelSize: 11
                        font.family: theme.font
                        Layout.alignment: Qt.AlignVCenter
                        Layout.maximumWidth: 200
                        elide: Text.ElideRight
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("media")
                        }
                    }

                    // volume
                    Text {
                        text: audio?.muted ? "🕪̶" : "🕪"
                        color: theme.textDim
                        font.pixelSize: 12
                        Layout.alignment: Qt.AlignVCenter
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("volume")
                            onWheel: (event) => {
                                if (!audio) return
                                const step = event.angleDelta.y > 0 ? 0.05 : -0.05
                                audio.volume = Math.max(0, Math.min(1.5, (audio.volume ?? 0) + step))
                            }
                        }
                    }

                    // battery
                    Text {
                        readonly property int pct: Math.round((battery?.percentage ?? 1) * 100)
                        readonly property bool charging: battery?.state === UPowerDeviceState.Charging
                        text: (charging ? "⚡" : "🔋") + " " + pct + "%"
                        color: pct <= 15 && !charging ? theme.red : theme.textDim
                        font.pixelSize: 11
                        font.family: theme.font
                        Layout.alignment: Qt.AlignVCenter
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("battery")
                        }
                    }

                    // power / session
                    Text {
                        text: "⏻"
                        color: theme.textDim
                        font.pixelSize: 13
                        Layout.alignment: Qt.AlignVCenter
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("power")
                        }
                    }
                }
            }
        }
    }

    // ══════════════════════════════════════════════════════════════════════
    //  POPOVERS — anchored under the bar, on the primary screen
    // ══════════════════════════════════════════════════════════════════════
    component PopoverBase: PanelWindow {
        default property alias content: col.data
        property int cardWidth: 280

        implicitWidth: cardWidth
        implicitHeight: col.implicitHeight + 24
        color: "transparent"
        anchors {
            top: true
            right: true
        }
        margins {
            top: theme.barHeight + 4
            right: 10
        }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10
        }

        // click-outside-to-close: transparent full-screen catcher behind the card
        MouseArea {
            anchors.fill: parent
            visible: false
        }
    }

    component Card: Rectangle {
        default property alias content: cardCol.data
        property int cardWidth: 280
        width: cardWidth
        implicitHeight: cardCol.implicitHeight + 20
        color: theme.bgCard
        border.color: "transparent"   // reference cards have no border
        border.width: 0
        radius: 0

        ColumnLayout {
            id: cardCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8
        }
    }

    // ── volume popover ──
    PopoverBase {
        visible: root.openPanel === "volume"
        screen: Quickshell.screens[0]

        Card {
            Text {
                text: "VOLUME"
                color: theme.textDim
                font.pixelSize: 10
                font.family: theme.font
                font.bold: true
            }
            RowLayout {
                spacing: 8
                Text {
                    text: audio?.muted ? "🕩" : "🕪"
                    color: theme.green
                    font.pixelSize: 14
                    MouseArea {
                        anchors.fill: parent
                        onClicked: if (audio) audio.muted = !audio.muted
                    }
                }
                Slider {
                    id: volSlider
                    Layout.fillWidth: true
                    from: 0; to: 150
                    value: audio ? audio.volume * 100 : 0
                    onMoved: if (audio) audio.volume = value / 100
                    // matrix-styled slider
                    background: Rectangle { color: theme.greenDim; height: 4; radius: 0 }
                    handle: Rectangle {
                        x: volSlider.position * (volSlider.width - width)
                        y: volSlider.height / 2 - height / 2
                        width: 12; height: 12; radius: 0
                        color: theme.green
                    }
                }
                Text {
                    text: Math.round((audio?.volume ?? 0) * 100) + "%"
                    color: theme.text
                    font.pixelSize: 11
                    font.family: theme.font
                    Layout.preferredWidth: 34
                }
            }
        }
    }

    // ── battery popover ──
    PopoverBase {
        visible: root.openPanel === "battery"
        screen: Quickshell.screens[0]

        Card {
            Text {
                text: "POWER"
                color: theme.textDim
                font.pixelSize: 10
                font.family: theme.font
                font.bold: true
            }
            RowLayout {
                spacing: 10
                Text {
                    text: {
                        const pct = Math.round((battery?.percentage ?? 1) * 100)
                        const charging = battery?.state === UPowerDeviceState.Charging
                        return (charging ? "⚡ " : "") + pct + "%"
                    }
                    color: theme.green
                    font.pixelSize: 22
                    font.family: theme.font
                    font.bold: true
                }
                ColumnLayout {
                    spacing: 2
                    Text {
                        text: {
                            const s = battery?.state
                            if (s === UPowerDeviceState.Charging) return "Charging"
                            if (s === UPowerDeviceState.Discharging) return "On battery"
                            if (s === UPowerDeviceState.FullyCharged) return "Full"
                            return "Unknown"
                        }
                        color: theme.textDim
                        font.pixelSize: 11
                        font.family: theme.font
                    }
                    Text {
                        text: {
                            const tte = battery?.timeToEmpty ?? 0
                            const ttf = battery?.timeToFull ?? 0
                            if (tte > 0) return "until empty: " + Qt.formatTime(new Date(tte * 1000), "hh:mm")
                            if (ttf > 0) return "until full: " + Qt.formatTime(new Date(ttf * 1000), "hh:mm")
                            return ""
                        }
                        color: theme.textDim
                        font.pixelSize: 10
                        font.family: theme.font
                        opacity: 0.7
                    }
                }
            }
        }
    }

    // ── media popover ──
    PopoverBase {
        visible: root.openPanel === "media" && root.media !== null
        screen: Quickshell.screens[0]

        Card {
            Text {
                text: "MEDIA"
                color: theme.textDim
                font.pixelSize: 10
                font.family: theme.font
                font.bold: true
            }
            Text {
                text: root.media?.trackTitle ?? root.media?.identity ?? "Unknown"
                color: theme.text
                font.pixelSize: 12
                font.family: theme.font
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                text: root.media?.trackArtists?.join(", ") ?? ""
                color: theme.textDim
                font.pixelSize: 10
                font.family: theme.font
                Layout.fillWidth: true
                elide: Text.ElideRight
                visible: text !== ""
            }
            RowLayout {
                spacing: 14
                Layout.alignment: Qt.AlignHCenter

                Text {
                    text: "⏮"
                    color: root.media?.canGoPrevious ? theme.green : theme.greenDim
                    font.pixelSize: 14
                    MouseArea { anchors.fill: parent; onClicked: root.media?.GoPrevious?.() ?? root.media?.previous?.() }
                }
                Text {
                    text: root.media?.isPlaying ? "⏸" : "▶"
                    color: theme.green
                    font.pixelSize: 16
                    MouseArea { anchors.fill: parent; onClicked: root.media?.TogglePlaying?.() ?? root.media?.togglePlaying?.() }
                }
                Text {
                    text: "⏭"
                    color: root.media?.canGoNext ? theme.green : theme.greenDim
                    font.pixelSize: 14
                    MouseArea { anchors.fill: parent; onClicked: root.media?.GoNext?.() ?? root.media?.next?.() }
                }
            }
        }
    }

    // ── power / session popover ──
    PopoverBase {
        visible: root.openPanel === "power"
        screen: Quickshell.screens[0]

        Card {
            Text {
                text: "SESSION"
                color: theme.textDim
                font.pixelSize: 10
                font.family: theme.font
                font.bold: true
            }

            Repeater {
                model: [
                    { label: "⏻  Suspend",   cmd: "systemctl suspend" },
                    { label: "↻  Reboot",     cmd: "systemctl reboot" },
                    { label: "⏼  Power off",  cmd: "systemctl poweroff" },
                    { label: "⏾  Lock",       cmd: "hyprlock" },
                    { label: "⏻  Log out",    cmd: "hyprctl dispatch exit" },
                ]

                delegate: Text {
                    required property var modelData
                    text: modelData.label
                    color: theme.text
                    font.pixelSize: 12
                    font.family: theme.font
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: parent.color = theme.bg
                        onExited: parent.color = theme.text
                        onClicked: {
                            Quickshell.execDetached({"command": "bash", "arguments": ["-c", modelData.cmd]})
                            root.openPanel = ""
                        }
                    }
                }
            }
        }
    }
}