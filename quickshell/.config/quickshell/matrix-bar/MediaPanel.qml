import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// Media widget (design "// now playing"): player switcher, art, seekable
// progress, transport + shuffle/loop, ±10s, show / quit the player, live
// output level visualizer (real Pipewire peaks, not decoration).
//   bar: click = open · right-click = play/pause · middle = next · wheel = prev/next
Popover {
    id: panel
    panel: "media"
    cardWidth: 420

    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld"))
    property var picked: null
    readonly property var player: (picked && players.includes(picked)) ? picked
                                 : players.find(p => p.isPlaying) ?? players[0] ?? null

    function duration(secs) {
        secs = Math.max(0, Math.floor(secs || 0))
        const h = Math.floor(secs / 3600), m = Math.floor(secs % 3600 / 60), s = secs % 60
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s).padStart(2, "0")
    }

    Timer {
        running: panel.shown && (panel.player?.isPlaying ?? false)
        interval: 1000; repeat: true
        onTriggered: panel.player?.positionChanged()
    }

    // visualizer: rolling history of the default sink's peak level
    PwNodePeakMonitor { id: peak; node: Pipewire.defaultAudioSink; enabled: panel.shown }
    property var history: Array(48).fill(0)
    Timer {
        running: panel.shown
        interval: 50; repeat: true
        onTriggered: panel.history = panel.history.slice(1).concat([peak.peak])
    }

    // ── players ──
    RowLayout {
        visible: panel.players.length > 1
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: panel.players
            delegate: HudButton {
                required property var modelData
                Layout.fillWidth: false
                label: modelData.identity || "player"
                icon: modelData.isPlaying ? "note" : ""
                active: modelData === panel.player
                onClicked: panel.picked = modelData
            }
        }
    }

    HudText { visible: !panel.player; text: "Nothing playing"; color: Theme.dim }

    RowLayout {
        visible: panel.player !== null
        spacing: 14
        Layout.fillWidth: true

        Rectangle {
            implicitWidth: 104
            implicitHeight: 104
            border.color: Theme.border
            border.width: 1
            gradient: Gradient {
                GradientStop { position: 0; color: "#001A06" }
                GradientStop { position: 1.4; color: Theme.green }
            }
            HudText { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "ｱﾊﾐ"; color: Theme.green; font.pixelSize: 26 }
            Image {
                id: art
                anchors.fill: parent
                anchors.margins: 1
                source: panel.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            MouseArea {
                anchors.fill: parent
                enabled: panel.player?.canRaise ?? false
                cursorShape: Qt.PointingHandCursor
                onClicked: { panel.player.raise(); Ui.openPanel = "" }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Caption { text: "// now playing · " + (panel.player?.identity ?? "") }
            HudText {
                text: panel.player?.trackTitle || "Unknown track"
                color: Theme.green
                font.bold: true
                font.pixelSize: 14
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            HudText { text: panel.player?.trackArtist ?? ""; color: Theme.mid; Layout.fillWidth: true; elide: Text.ElideRight; visible: text !== "" }
            HudText { text: panel.player?.trackAlbum ?? ""; color: Theme.dim; Layout.fillWidth: true; elide: Text.ElideRight; visible: text !== "" }
            Meter {
                Layout.fillWidth: true
                Layout.topMargin: 6
                interactive: panel.player?.canSeek ?? false
                value: (panel.player?.length ?? 0) > 0 ? panel.player.position / panel.player.length : 0
                onMoved: v => { if (panel.player) panel.player.position = v * panel.player.length }
            }
            RowLayout {
                Layout.fillWidth: true
                HudText { text: panel.duration(panel.player?.position); color: Theme.dim }
                Item { Layout.fillWidth: true }
                HudText { text: panel.duration(panel.player?.length); color: Theme.dim }
            }
        }
    }

    // visualizer
    Row {
        visible: panel.player !== null
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        spacing: 3
        Repeater {
            model: panel.history
            delegate: Rectangle {
                required property real modelData
                anchors.bottom: parent.bottom
                width: (panel.cardWidth - 32 - 47 * 3) / 48
                height: Math.max(2, 36 * Math.min(1, modelData))
                color: Theme.green
                opacity: 0.45 + Math.min(1, modelData) * 0.55
            }
        }
    }

    // transport
    RowLayout {
        visible: panel.player !== null
        Layout.fillWidth: true
        spacing: 8
        HudButton {
            icon: "shuffle"
            Layout.fillWidth: false
            available: panel.player?.shuffleSupported ?? false
            active: panel.player?.shuffle ?? false
            onClicked: panel.player.shuffle = !panel.player.shuffle
        }
        HudButton { label: "-10s"; available: panel.player?.canSeek ?? false; onClicked: panel.player.seek(-10) }
        HudButton { label: "⏮"; available: panel.player?.canGoPrevious ?? false; onClicked: panel.player.previous() }
        HudButton {
            label: panel.player?.isPlaying ? "⏸" : "▶"
            active: true
            available: panel.player?.canTogglePlaying ?? false
            onClicked: panel.player.togglePlaying()
        }
        HudButton { label: "⏭"; available: panel.player?.canGoNext ?? false; onClicked: panel.player.next() }
        HudButton { label: "+10s"; available: panel.player?.canSeek ?? false; onClicked: panel.player.seek(10) }
        HudButton {
            icon: "repeat"
            Layout.fillWidth: false
            label: panel.player?.loopState === MprisLoopState.Track ? "1" : ""
            available: panel.player?.loopSupported ?? false
            active: (panel.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
            onClicked: {
                const s = panel.player.loopState
                panel.player.loopState = s === MprisLoopState.None ? MprisLoopState.Playlist
                                       : s === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
            }
        }
    }

    // the app itself (what its tray icon used to offer)
    RowLayout {
        visible: (panel.player?.canRaise ?? false) || (panel.player?.canQuit ?? false)
        Layout.fillWidth: true
        spacing: 8
        HudButton {
            label: "show " + (panel.player?.identity ?? "")
            visible: panel.player?.canRaise ?? false
            onClicked: { panel.player.raise(); Ui.openPanel = "" }
        }
        HudButton {
            label: "quit"
            danger: true
            Layout.fillWidth: false
            visible: panel.player?.canQuit ?? false
            onClicked: { panel.player.quit(); Ui.openPanel = "" }
        }
    }
}
