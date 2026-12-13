import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Clipboard history (cliphist): search, text previews, image thumbnails.
//   SUPER+C · type to filter · ↑↓ select · ↵ copy · ⇧Del remove · Esc close
Popover {
    id: panel
    panel: "clipboard"
    cardWidth: 560
    grabKeys: true

    property var entries: []        // [{ id, text, isImage, ext, dims, size }]
    property int sel: 0
    property string query: ""
    property bool thumbsReady: false
    property bool armWipe: false
    readonly property string cacheDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/matrix-clip"

    readonly property var filtered: {
        const q = query.trim().toLowerCase()
        if (!q) return entries
        return entries.filter(e => (e.isImage ? "image " + e.ext + " " + e.dims : e.text).toLowerCase().includes(q))
    }
    onFilteredChanged: sel = Math.min(sel, Math.max(0, filtered.length - 1))

    function reload() { thumbsReady = false; lister.running = true }
    function idOk(e) { return e && /^\d+$/.test(e.id) }
    function copy(e) {
        if (!idOk(e)) return
        Ui.openPanel = ""
        Ui.run("printf '%s\\t\\n' " + e.id + " | cliphist decode | wl-copy")
    }
    function remove(e) {
        if (!idOk(e)) return
        remover.command = ["bash", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete', "_", e.id, e.raw]
        remover.running = true
    }

    onShownChanged: {
        if (!shown) return
        query = ""; search.text = ""; sel = 0; armWipe = false
        reload()
        search.forceActiveFocus()
    }

    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const l of text.split("\n")) {
                    const t = l.indexOf("\t")
                    if (t < 1) continue
                    const id = l.slice(0, t), raw = l.slice(t + 1)
                    const m = raw.match(/^\[\[ binary data (.+?) (\w+) (\d+x\d+) \]\]$/)
                    out.push(m ? { id, raw, isImage: true, size: m[1], ext: m[2], dims: m[3], text: "" }
                               : { id, raw, isImage: false, text: raw.trim() })
                    if (out.length >= 200) break
                }
                panel.entries = out
                // decode thumbnails for the first images into a runtime cache
                const ids = out.filter(e => e.isImage).slice(0, 40).map(e => e.id)
                if (ids.length) {
                    thumbs.command = ["bash", "-c",
                        'd="$1"; shift; mkdir -p "$d"; for id in "$@"; do [ -s "$d/$id.png" ] || printf "%s\\t\\n" "$id" | cliphist decode > "$d/$id.png" 2>/dev/null; done',
                        "_", panel.cacheDir].concat(ids)
                    thumbs.running = true
                } else panel.thumbsReady = true
            }
        }
    }
    Process { id: thumbs; onExited: panel.thumbsReady = true }
    Process { id: remover; onExited: panel.reload() }
    Process { id: wiper; command: ["cliphist", "wipe"]; onExited: panel.reload() }

    // ── header + search ──
    RowLayout {
        Layout.fillWidth: true
        Icon { name: "clip"; size: 14 }
        Caption { text: "// clipboard"; Layout.fillWidth: true }
        HudText { text: panel.filtered.length + " / " + panel.entries.length; color: Theme.dim }
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 36
        color: "transparent"
        border.color: search.activeFocus ? Theme.green : Theme.border
        border.width: 1
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8
            HudText { text: "❯"; color: Theme.green; font.bold: true }
            Item {
                Layout.fillWidth: true
                implicitHeight: search.implicitHeight
                HudText {
                    visible: search.text === ""
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search history…"
                    color: Theme.dim
                }
                TextInput {
                    id: search
                    anchors.fill: parent
                    color: Theme.green
                    selectionColor: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 13
                    clip: true
                    focus: true
                    cursorDelegate: Rectangle {
                        width: 8; color: Theme.green; visible: search.activeFocus
                        // only while focused: a looping animation anywhere keeps Qt's render
                        // loop (the always-visible bar) redrawing at full rate -> iGPU heat
                        SequentialAnimation on opacity { running: search.activeFocus; loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                    }
                    onTextChanged: { panel.query = text; panel.sel = 0 }
                    Keys.onDownPressed: panel.sel = Math.min(panel.sel + 1, panel.filtered.length - 1)
                    Keys.onUpPressed: panel.sel = Math.max(panel.sel - 1, 0)
                    Keys.onReturnPressed: panel.copy(panel.filtered[panel.sel])
                    Keys.onEscapePressed: Ui.openPanel = ""
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)) {
                            panel.remove(panel.filtered[panel.sel]); event.accepted = true
                        } else if (event.key === Qt.Key_PageDown) {
                            panel.sel = Math.min(panel.sel + 8, panel.filtered.length - 1); event.accepted = true
                        } else if (event.key === Qt.Key_PageUp) {
                            panel.sel = Math.max(panel.sel - 8, 0); event.accepted = true
                        }
                    }
                }
            }
        }
    }

    // ── list ──
    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(440, Math.max(40, contentHeight))
        clip: true
        spacing: 2
        model: panel.filtered
        currentIndex: panel.sel
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: index === panel.sel
            width: list.width
            height: modelData.isImage ? 72 : Math.min(54, Math.max(32, preview.implicitHeight + 14))
            color: selected ? Qt.rgba(0, 1, 0.25, 0.10) : rowMouse.containsMouse ? Theme.dark : "transparent"
            border.color: selected ? Theme.green : "transparent"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 12

                // image thumbnail
                Rectangle {
                    visible: row.modelData.isImage
                    implicitWidth: 96
                    implicitHeight: 56
                    color: "transparent"
                    border.color: Theme.border
                    border.width: 1
                    Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        source: row.modelData.isImage && panel.thumbsReady ? "file://" + panel.cacheDir + "/" + row.modelData.id + ".png" : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        sourceSize: Qt.size(192, 112)
                    }
                }

                HudText {
                    id: preview
                    Layout.fillWidth: true
                    text: row.modelData.isImage ? row.modelData.ext.toUpperCase() + " image · " + row.modelData.dims + " · " + row.modelData.size
                                                : row.modelData.text
                    color: row.selected ? Theme.green : Theme.mid
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                HudText { text: row.modelData.id; color: Theme.border; font.pixelSize: 10 }
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => {
                    if (event.button === Qt.RightButton) panel.remove(row.modelData)
                    else panel.copy(row.modelData)
                }
            }
        }

        HudText {
            anchors.centerIn: parent
            visible: list.count === 0
            text: panel.entries.length === 0 ? "clipboard history is empty" : "no match"
            color: Theme.dim
        }
    }

    // ── footer ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 14
        HudText { text: "↵ copy · ⇧del / right-click remove · esc close"; color: Theme.dim; font.pixelSize: 10; Layout.fillWidth: true }
        HudButton {
            Layout.fillWidth: false
            implicitHeight: 24
            icon: "trash"
            label: panel.armWipe ? "SURE?" : "Wipe"
            danger: panel.armWipe
            onClicked: {
                if (!panel.armWipe) { panel.armWipe = true; disarm.restart() }
                else { panel.armWipe = false; wiper.running = true }
                search.forceActiveFocus()
            }
        }
        Timer { id: disarm; interval: 3000; onTriggered: panel.armWipe = false }
    }
}
