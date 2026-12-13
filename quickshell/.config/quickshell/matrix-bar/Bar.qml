import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import QtQuick.Effects

// Floating HUD top bar (one per screen).
//  left:   launcher glyph · workspaces · active window
//  center: HH:mm // DDD DD MMM
//  right:  media · cpu · ram · temp · net rate │ layout · session · vol · bt · net · battery · bell
//  Every item opens its widget (left click); right/middle/wheel are quick actions.
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "matrix-bar"
    anchors { top: true; left: true; right: true }
    margins { top: Theme.barMargin; left: Theme.barMargin; right: Theme.barMargin }
    implicitHeight: Theme.barHeight
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Theme.barHeight
    color: "transparent"

    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var battery: UPower.displayDevice
    readonly property var adapter: Bluetooth.defaultAdapter
    // media players (playerctld is a proxy that mirrors the active one: skip it);
    // the widget follows whatever plays, else stays on the last open player, paused
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld"))
    readonly property var media: players.find(p => p.isPlaying) ?? players[0] ?? null

    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
    IdleInhibitor { window: bar; enabled: Ui.caffeine }

    function open(name, item) { Ui.toggle(name, bar.screen, item.centerX()) }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    // keyboard layout: initial from hyprctl, then live from `activelayout` events
    property string layout: ""
    function shortLayout(name) {
        const m = name.match(/\(([A-Z]{2,3})\)/)
        return m ? m[1] : name.slice(0, 2).toUpperCase()
    }
    Process {
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards
                    const main = kb.find(k => k.main) ?? kb[0]
                    if (main) bar.layout = bar.shortLayout(main.active_keymap)
                } catch (e) {}
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activelayout") return
            const parts = event.data.split(",")
            bar.layout = bar.shortLayout(parts[parts.length - 1])
        }
    }

    HudFrame { anchors.fill: parent }

    // ── left ───────────────────────────────────────────────────────────────
    RowLayout {
        id: left
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        // launcher glyph (Config.logo, mirrored like the film's code rain)
        // Alive: every 30–60s (and on hover) it scrambles through half-width
        // katakana, flickering, then decodes back to the glyph — slowing as it locks.
        Rectangle {
            id: logoBox
            implicitHeight: 22
            implicitWidth: Math.max(22, logoMetrics.width + 10)   // sized to the real glyph: no jitter while scrambling
            color: launchMouse.containsMouse ? Theme.dark : "transparent"
            border.color: Theme.green
            border.width: 1

            readonly property string pool: "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ012345789Z:・=*+-<>¦"
            readonly property int totalFrames: 12
            property int frame: 0                 // 0 = settled
            property string scrambled: ""

            function glitch() {
                if (!Config.logoGlitch || frame > 0) return
                frame = totalFrames
                step()
                frameTimer.start()
            }
            function step() {
                scrambled = pool.charAt(Math.floor(Math.random() * pool.length))
                // ease out: fast noise first, slower as it locks onto the glyph
                frameTimer.interval = 35 + (totalFrames - frame) * 9
            }

            TextMetrics { id: logoMetrics; font: logo.font; text: Config.logo }
            Connections { target: Ui; function onGlitchLogo() { logoBox.glitch() } }

            Timer {
                id: frameTimer
                repeat: true
                onTriggered: {
                    if (--logoBox.frame <= 0) { stop(); return }
                    logoBox.step()
                }
            }
            Timer {
                id: idleTimer
                running: Config.logoGlitch
                interval: 30000
                onTriggered: {
                    logoBox.glitch()
                    interval = 30000 + Math.random() * 30000
                    restart()
                }
            }

            Text {
                id: logo
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: logoBox.frame > 0 ? Math.round(Math.random() * 2 - 1) : 0
                text: logoBox.frame > 0 ? logoBox.scrambled : Config.logo
                color: logoBox.frame > 0 && logoBox.frame % 3 === 0 ? Theme.light : Theme.green
                opacity: logoBox.frame > 0 ? 0.55 + Math.random() * 0.45 : 1
                font.family: Theme.cjkFont
                font.pixelSize: 15
                font.bold: true
                transform: Scale { xScale: Config.logoMirror ? -1 : 1; origin.x: logo.width / 2 }
                layer.enabled: true
                layer.effect: Glow {}
            }
            MouseArea {
                id: launchMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: logoBox.glitch()
                onClicked: Quickshell.execDetached(["qs", "-c", "matrix-launcher", "ipc", "call", "matrix-launcher", "toggle"])
            }
        }

        // workspaces: only ones with windows, plus the focused one (sorted by id)
        Row {
            spacing: 4
            Repeater {
                model: {
                    const focused = Hyprland.focusedWorkspace?.id
                    return Hyprland.workspaces.values
                        .filter(w => w.id > 0 && (w.id === focused || (w.toplevels?.values?.length ?? 0) > 0))
                        .map(w => w.id)
                        .sort((a, b) => a - b)
                }
                delegate: Rectangle {
                    id: ws
                    required property int modelData
                    readonly property var workspace: Hyprland.workspaces.values.find(w => w.id === modelData) ?? null
                    readonly property bool active: Hyprland.focusedWorkspace?.id === modelData
                    readonly property bool occupied: (workspace?.toplevels?.values?.length ?? 0) > 0
                    readonly property bool urgent: workspace?.urgent ?? false

                    width: Math.max(24, wsLabel.implicitWidth + 10)
                    height: 22
                    color: active ? Theme.green : wsMouse.containsMouse ? Theme.dark : "transparent"
                    border.width: active || !(occupied || urgent) ? 0 : 1
                    border.color: urgent ? Theme.red : Theme.border
                    layer.enabled: active
                    layer.effect: Glow { shadowBlur: 0.8 }

                    HudText {
                        id: wsLabel
                        anchors.centerIn: parent
                        text: ws.modelData
                        color: ws.active ? Theme.bg : ws.occupied ? Theme.green : Theme.dim
                        font.bold: ws.active
                    }
                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.modelData} })`)
                    }
                }
            }
        }
    }

    // active window: "Class — title", elided before the clock
    //   click = window widget · middle = close window
    BarItem {
        id: titleItem
        anchors.left: left.right
        anchors.leftMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, center.x - 24 - x)
        visible: titleText.text !== ""
        onClicked: bar.open("window", titleItem)
        onMiddleClicked: Hyprland.dispatch("hl.dsp.window.close()")
        HudText {
            id: titleText
            Layout.maximumWidth: Math.max(0, center.x - 24 - titleItem.x)
            elide: Text.ElideRight
            text: {
                const t = ToplevelManager.activeToplevel
                if (!t || !t.activated) return ""
                let cls = (t.appId ?? "").split(".").pop()
                cls = cls.charAt(0).toUpperCase() + cls.slice(1)
                const title = t.title ?? ""
                if (!cls || title.toLowerCase() === cls.toLowerCase()) return title || cls
                return cls + " — " + title
            }
        }
    }

    // ── center: clock ──────────────────────────────────────────────────────
    BarItem {
        id: center
        anchors.centerIn: parent
        spacing: 12
        onClicked: bar.open("clock", center)
        HudText {
            text: Qt.formatTime(clock.date, "HH:mm")
            color: Theme.green
            font.bold: true
            layer.enabled: true
            layer.effect: Glow { shadowOpacity: 0.6 }
        }
        HudText { text: "//"; color: Theme.dim }
        HudText {
            text: Qt.formatDate(clock.date, "ddd dd MMM").toUpperCase()
            color: Theme.light
            font.bold: true
        }
    }

    // ── right ──────────────────────────────────────────────────────────────
    RowLayout {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        // now playing: while a player is open; dim and marked ‖ when paused.
        // This is the one place an app's playback lives: its own tray icon is
        // hidden (see tray below), raise / quit are in the media panel.
        BarItem {
            id: mediaItem
            visible: bar.media !== null
            onClicked: bar.open("media", mediaItem)
            onRightClicked: bar.media?.togglePlaying()
            onMiddleClicked: bar.media?.next()
            onScrolled: event => event.angleDelta.y > 0 ? bar.media?.previous() : bar.media?.next()
            Icon { name: "note"; size: 14; color: bar.media?.isPlaying ? Theme.green : Theme.dim }
            HudText {
                text: (bar.media?.isPlaying ? "" : "‖ ") + (bar.media?.trackTitle || bar.media?.identity || "")
                color: bar.media?.isPlaying ? Theme.green : Theme.dim
                Layout.maximumWidth: 180
                elide: Text.ElideRight
            }
        }

        // privacy: red, glowing — only while mic / camera / screen is in use
        BarItem {
            id: privItem
            visible: Privacy.active
            spacing: 4
            onClicked: bar.open("privacy", privItem)
            Rectangle {
                implicitWidth: privRow.implicitWidth + 12
                implicitHeight: 20
                color: Qt.rgba(1, 0, 0.24, 0.12)
                border.color: Theme.red
                border.width: 1
                SequentialAnimation on opacity {
                    running: privItem.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.55; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutSine }
                }
                Row {
                    id: privRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon { visible: Privacy.micActive; name: "mic"; size: 13; color: Theme.red }
                    Icon { visible: Privacy.camActive; name: "cam"; size: 13; color: Theme.red }
                    Icon { visible: Privacy.screenActive; name: "screen"; size: 13; color: Theme.red }
                }
                layer.enabled: true
                layer.effect: Glow { tint: Theme.red; shadowBlur: 0.6 }
            }
        }

        // system cluster → system widget
        BarItem {
            id: sysItem
            spacing: 16
            onClicked: bar.open("system", sysItem)
            RowLayout {
                spacing: 6
                Icon { name: "cpu" }
                HudText { text: SysStat.cpu + "%"; color: Theme.green }
            }
            HudText { text: "RAM " + SysStat.mem + "%" }
            HudText {
                visible: SysStat.temp > 0
                text: SysStat.temp + "°C"
                color: SysStat.temp >= 85 ? Theme.red : Theme.mid
            }
            HudText { text: "↓ " + SysStat.rate(SysStat.rx) }
        }

        HudText { text: "│"; color: Theme.border }

        // system tray: icons tinted phosphor; left = activate, right = themed menu,
        // middle = secondary action, wheel = app scroll. Passive items are hidden
        // (the StatusNotifier spec allows it): Spotify's icon is passive, has no
        // left-click action, and the media widget already covers it.
        Repeater {
            model: SystemTray.items
            delegate: BarItem {
                id: tray
                required property var modelData
                visible: modelData.status !== Status.Passive
                onClicked: {
                    if (modelData.onlyMenu && modelData.hasMenu) { Ui.trayItem = modelData; bar.open("tray", tray) }
                    else modelData.activate()
                }
                onRightClicked: if (modelData.hasMenu) { Ui.trayItem = modelData; bar.open("tray", tray) }
                onMiddleClicked: modelData.secondaryActivate()
                onScrolled: event => modelData.scroll(event.angleDelta.y / 120, false)
                Item {
                    implicitWidth: 16
                    implicitHeight: 16
                    Image {
                        id: trayIcon
                        anchors.fill: parent
                        source: tray.modelData.icon
                        sourceSize: Qt.size(32, 32)
                        smooth: true
                        visible: false
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: trayIcon
                        colorization: 1.0
                        colorizationColor: tray.modelData.status === Status.NeedsAttention ? Theme.red : Theme.green
                        brightness: 0.1
                    }
                }
            }
        }

        HudText { visible: bar.layout !== ""; text: bar.layout }

        // session menu
        BarItem {
            id: session
            onClicked: bar.open("power", session)
            Rectangle {
                implicitWidth: 16
                implicitHeight: 16
                radius: 8
                color: session.hovered ? Theme.border : Theme.dark
                border.color: Theme.dim
                border.width: 1
            }
        }

        // volume: click = widget · right = mute out · middle = mute mic · wheel = ±5%
        BarItem {
            id: volItem
            onClicked: bar.open("volume", volItem)
            onRightClicked: if (bar.audio) bar.audio.muted = !bar.audio.muted
            onMiddleClicked: {
                const mic = Pipewire.defaultAudioSource?.audio
                if (mic) mic.muted = !mic.muted
            }
            onScrolled: event => {
                if (!bar.audio) return
                const step = event.angleDelta.y > 0 ? 0.05 : -0.05
                bar.audio.volume = Math.max(0, Math.min(1.5, bar.audio.volume + step))
            }
            Icon {
                name: bar.audio?.muted ? "mute" : "vol"
                color: bar.audio?.muted ? Theme.dim : Theme.green
            }
            Icon {
                visible: Pipewire.defaultAudioSource?.audio?.muted ?? false
                name: "micoff"
                size: 14
                color: Theme.red
            }
        }

        // bluetooth: click = widget · right = power on/off
        BarItem {
            id: btItem
            visible: bar.adapter !== null
            onClicked: bar.open("bluetooth", btItem)
            onRightClicked: bar.adapter.enabled = !bar.adapter.enabled
            Icon { name: "bt"; color: bar.adapter?.enabled ? Theme.green : Theme.dim }
            HudText {
                readonly property int n: bar.adapter?.devices?.values?.filter(d => d.connected).length ?? 0
                visible: n > 0
                text: n
                color: Theme.green
            }
        }

        // network: click = widget · right = Wi-Fi radio on/off
        BarItem {
            id: netItem
            onClicked: bar.open("network", netItem)
            onRightClicked: Ui.run("[ \"$(nmcli radio wifi)\" = enabled ] && nmcli radio wifi off || nmcli radio wifi on")
            Icon {
                name: SysStat.net === "ethernet" ? "eth" : "wifi"
                color: SysStat.net !== "" ? Theme.green : Theme.dim
            }
        }

        BarItem {
            id: bat
            visible: bar.battery?.isLaptopBattery ?? false
            onClicked: bar.open("battery", bat)
            onScrolled: event => Ui.brightnessStep(event.angleDelta.y > 0 ? "5%+" : "5%-")
            readonly property int pct: Math.round((bar.battery?.percentage ?? 1) * 100)
            readonly property bool charging: bar.battery?.state === UPowerDeviceState.Charging
                                          || bar.battery?.state === UPowerDeviceState.PendingCharge
            readonly property color tint: pct <= 15 && !charging ? Theme.red : Theme.green
            Icon { visible: Ui.caffeine; name: "coffee"; size: 14 }
            Icon { name: bat.charging ? "bolt" : "bat"; color: bat.tint }
            HudText { text: bat.pct + "%"; color: bat.tint }
        }

        // notifications: click = widget · right = do-not-disturb
        BarItem {
            id: bellItem
            onClicked: bar.open("notifs", bellItem)
            onRightClicked: Notifs.dnd = !Notifs.dnd
            Item {
                implicitWidth: 16
                implicitHeight: 16
                Icon { name: Notifs.dnd ? "dnd" : "bell"; color: Notifs.list.length > 0 ? Theme.green : Theme.dim }
                Rectangle {
                    visible: Notifs.unread
                    x: 12; y: -4
                    width: 8; height: 8
                    color: Theme.green
                    layer.enabled: true
                    layer.effect: Glow {}
                }
            }
        }
    }
}
