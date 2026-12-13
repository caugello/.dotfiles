// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX LAUNCHER — quickshell floating app launcher
//  HUD card (same look as matrix-bar's widgets): search + app list + file
//  search (fzf/ripgrep). Phosphor palette, corner brackets, mono font.
//
//  Apps: cached desktop entries ranked in JS, frequently launched first
//  (history in ~/.local/state/matrix-launcher/usage.json).
//  Files: fzf over an index from scripts/index-files.sh (refreshed on open),
//  ripgrep for contents; both async and capped, see "keystroke path" below.
//
//  Run standalone:  quickshell -d --config matrix-launcher
//  Toggle via IPC:  qs -c matrix-launcher ipc call matrix-launcher toggle
//                   ... search <text>  /  find <text>   (open prefilled; find = files)
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick.Effects

ShellRoot {
    id: root

    // ── theme: mirrors matrix-bar/Theme.qml (HUD palette) ──────────────────
    QtObject {
        id: theme
        readonly property color panelBg:  Qt.rgba(2 / 255, 10 / 255, 4 / 255, 0.94)
        readonly property color bg:       "#020A04"
        readonly property color border:   "#003B00"
        readonly property color green:    "#00FF41"   // primary / active
        readonly property color mid:      "#00B82E"   // body text
        readonly property color dim:      "#008F11"   // labels, idle
        readonly property color light:    "#66FF8C"   // highlights
        readonly property color dark:     "#06260D"   // hover fill
        readonly property color selBg:    Qt.rgba(0, 1, 0.25, 0.10)
        readonly property string font:    "Source Code Pro"
        readonly property string cjkFont: "Noto Sans CJK JP"
        readonly property int   cardW:    640
        readonly property int   cardH:    440
        readonly property int   rowH:     44
        readonly property int   iconSize: 26
        readonly property int   bracket:  14
    }

    property bool open: false
    property string query: ""
    property int selIndex: 0
    property string mode: "apps"   // "apps" | "files"

    readonly property string home: Quickshell.env("HOME")
    readonly property string indexFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/matrix-launcher/files.txt"
    readonly property string stateDir: root.home + "/.local/state/matrix-launcher"

    onOpenChanged: {
        if (open) {
            root.reindex()                       // ~40 ms, async; results stay usable meanwhile
            root.appResults = root.rankApps("")  // usage order may have changed
        } else {
            searchField.text = ""
            root.selIndex = 0
            root.launchPending = false
            nameSearch.cancel(); contentSearch.cancel()
        }
    }

    // ── IPC: toggle / open / close from a keybind or the bar ──────────────
    IpcHandler {
        target: "matrix-launcher"

        function toggle(): void { root.open = !root.open }
        function show(): void   { root.open = true }
        function hide(): void   { root.open = false }
        function isOpen(): bool { return root.open }
        // open prefilled: `search <text>` in the current mode, `find <text>` in files
        function search(text: string): void { root.open = true; searchField.text = text }
        function find(text: string): void { root.mode = "files"; search(text) }
    }

    // ══════════════════════════════════════════════════════════════════════
    //  The keystroke path does no heavy work on the UI thread:
    //   • apps:  ~50 cached entries, scored in JS (µs)
    //   • files: fzf over a prebuilt index and ripgrep for contents, both
    //            async, newest query wins, old processes are killed, output
    //            capped. The list keeps showing the previous results until
    //            the new ones land, so it never flashes empty.
    //   • rows go through a ScriptModel keyed by id/path: rows that survive
    //     a keystroke keep their delegate (icon + effect) instead of being
    //     rebuilt.
    // ══════════════════════════════════════════════════════════════════════

    // ── apps ──────────────────────────────────────────────────────────────
    property var appCache: []          // [{key,id,name,generic,keywords,iconUrl,command,workingDirectory}]
    property var appResults: []

    function rebuildCache() {
        const out = []
        const entries = DesktopEntries.applications.values ?? []
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i]
            if (!e || e.noDisplay) continue
            let iconUrl = ""
            if (e.icon) iconUrl = Quickshell.iconPath(e.icon, true) || (e.icon.startsWith("/") ? e.icon : "")
            const name = e.name ?? ""
            const generic = e.genericName ?? ""
            const keywords = e.keywords ?? []
            out.push({
                key: "a:" + (e.id ?? name),
                id: e.id ?? "", name: name, generic: generic, iconUrl: iconUrl,
                command: e.command ?? [], workingDirectory: e.workingDirectory ?? "",
                // pre-lowered once, not per keystroke
                lname: name.toLowerCase(), lgeneric: generic.toLowerCase(), lid: (e.id ?? "").toLowerCase(),
                lkeywords: keywords.map(k => (k ?? "").toLowerCase()),
                initials: name.split(/[\s\-_.]+/).filter(w => w).map(w => w[0].toLowerCase()).join("")
            })
        }
        root.appCache = out
        root.appResults = root.rankApps(root.mode === "apps" ? root.query : "")
    }

    Timer { id: cacheTimer; interval: 250; onTriggered: root.rebuildCache() }   // entries arrive one by one
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { cacheTimer.restart() }
    }

    // launch history → frequently used apps float up (empty query = most used first)
    property var usage: ({})           // id → { n, t }
    FileView {
        id: usageFile
        path: root.stateDir + "/usage.json"
        printErrors: false
        onLoaded: { try { root.usage = JSON.parse(text()) || {} } catch (e) { root.usage = {} } }
    }
    function usageBoost(id) {
        const u = root.usage[id]
        if (!u) return 0
        const days = (Date.now() - u.t) / 86400000
        return Math.min(25, 8 * Math.log2(1 + u.n) / (1 + days / 14))   // < gap between match tiers
    }
    function recordLaunch(id) {
        const u = Object.assign({}, root.usage)
        u[id] = { n: (u[id]?.n ?? 0) + 1, t: Date.now() }
        root.usage = u
        usageFile.setText(JSON.stringify(u))
    }

    // name prefix > name word / initials > description word > name contains
    //   > description contains > id > keyword word > keyword contains
    function rankApps(query) {
        const q = query.trim().toLowerCase()
        const src = root.appCache
        const scored = []
        for (let i = 0; i < src.length; i++) {
            const a = src[i]
            let s = 0
            if (!q) s = 1
            else if (a.lname.startsWith(q)) s = 200
            else if (a.lname.includes(" " + q) || a.initials.startsWith(q)) s = 160
            else if (a.lgeneric.startsWith(q) || a.lgeneric.includes(" " + q)) s = 135
            else if (a.lname.includes(q)) s = 120
            else if (a.lgeneric.includes(q)) s = 80
            else if (a.lid.includes(q)) s = 50
            else if (a.lkeywords.some(k => k.startsWith(q))) s = 40
            else if (a.lkeywords.some(k => k.includes(q))) s = 30
            if (s > 0) scored.push({ a: a, s: s + root.usageBoost(a.id) })
        }
        scored.sort((x, y) => y.s - x.s || x.a.lname.localeCompare(y.a.lname))
        return scored.map(x => x.a)
    }

    // ── files ─────────────────────────────────────────────────────────────
    property int fileCount: 0
    property bool fileIndexReady: false
    property bool launchPending: false   // ↵ pressed before the newest results landed

    Process {
        id: indexProc
        command: [Quickshell.shellDir + "/scripts/index-files.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(text)
                if (n > 0) { root.fileCount = n; root.fileIndexReady = true }
            }
        }
    }
    function reindex() { if (!indexProc.running) indexProc.running = true }

    // An async search: run(argv) supersedes whatever is in flight (killed, its
    // output dropped); output is capped at `limit` lines, then the process is
    // stopped. `results` only changes when a run completes.
    component Search: Process {
        id: s
        property int limit: 60
        property var results: []
        property bool busy: false
        property var _next: null
        property int _gen: 0
        property int _runGen: -1
        property var _buf: []
        signal landed()

        function run(argv) {
            _gen++; _next = argv; busy = true
            if (running) running = false        // onExited starts _next
            else _start()
        }
        function cancel() {
            _gen++; _next = null; busy = false; results = []
            if (running) running = false
        }
        function _start() {
            _buf = []; _runGen = _gen
            command = _next; _next = null
            running = true
        }
        stdout: SplitParser {
            onRead: line => {
                if (s._runGen !== s._gen || s._buf.length >= s.limit) return
                s._buf.push(line)
                if (s._buf.length >= s.limit) s.running = false
            }
        }
        onExited: {
            if (_next) { _start(); return }
            if (_runGen !== _gen) return         // cancelled
            results = _buf
            busy = false
            landed()
        }
    }

    Search {
        id: nameSearch
        limit: 60
        onLanded: root.afterLanding()
    }
    Search {
        id: contentSearch
        limit: 40
        onLanded: root.afterLanding()
    }

    // fzf pass is cheap (~15 ms on ~13k paths): short debounce just coalesces key repeat
    Timer {
        id: nameTimer
        interval: 30
        onTriggered: {
            const q = root.query.trim()
            if (!q) { nameSearch.cancel(); return }
            nameSearch.run(["sh", "-c", 'exec fzf --scheme=path --filter="$1" < "$2"', "sh", q, root.indexFile])
        }
    }
    // content: wait until typing pauses; ripgrep stops early once 40 hits are in
    Timer {
        id: contentTimer
        interval: 300
        onTriggered: {
            const q = root.query.trim()
            if (q.length < 3) { contentSearch.cancel(); return }
            contentSearch.run(["rg", "--fixed-strings", "--smart-case", "--line-number", "--no-heading",
                               "--with-filename", "--max-columns", "160", "--max-count", "1",
                               "--max-filesize", "2M", "--no-messages", "-g", "!**/go/pkg/**",
                               "--", q, root.home, root.home + "/.dotfiles"])
        }
    }

    property var fileRows: {
        const out = []
        const seen = {}
        const names = nameSearch.results
        for (let i = 0; i < names.length; i++) {
            const p = names[i]
            if (seen[p]) continue
            seen[p] = true
            out.push({ key: "f:" + p, kind: "file", path: p, line: "", text: "" })
        }
        const hits = contentSearch.results
        for (let i = 0; i < hits.length; i++) {
            const l = hits[i]
            const c1 = l.indexOf(":"), c2 = l.indexOf(":", c1 + 1)
            if (c1 < 0 || c2 < 0) continue
            const p = l.slice(0, c1), ln = l.slice(c1 + 1, c2)
            out.push({ key: "c:" + p + ":" + ln, kind: "content", path: p, line: ln, text: l.slice(c2 + 1) })
        }
        return out
    }

    readonly property var rows: root.mode === "apps" ? root.appResults : root.fileRows
    ScriptModel { id: rowModel; values: root.rows; objectProp: "key" }
    // rows are diffed in place (no model reset), so the view keeps its scroll
    // offset; on fresh results with the top row selected, show the top
    onRowsChanged: if (root.selIndex === 0) Qt.callLater(() => listView.positionViewAtBeginning())

    // one entry point per keystroke / mode switch
    function search() {
        root.selIndex = 0
        if (root.mode === "apps") {
            root.appResults = root.rankApps(root.query)
        } else {
            nameTimer.restart()
            contentTimer.restart()
        }
    }

    function activate() {
        if (root.mode === "apps") {
            root.launchApp(root.appResults[root.selIndex])
        } else if (root.selIndex === 0 && nameSearch.busy && root.query.trim() !== "") {
            root.launchPending = true          // open the top hit for what was typed, not the stale one
        } else {
            const row = root.fileRows[root.selIndex]
            if (row) root.openPath(row.path)
        }
    }
    function afterLanding() {
        if (!root.launchPending || nameSearch.busy) return
        root.launchPending = false
        const row = root.fileRows[0]
        if (row) root.openPath(row.path)
    }

    onModeChanged: { if (mode === "files") root.reindex(); search() }

    function openPath(p) {
        if (!p) return
        root.open = false
        Quickshell.execDetached(["xdg-open", p])
    }

    function launchApp(entry) {
        if (!entry) return
        root.open = false
        root.recordLaunch(entry.id)
        let cmd = (entry.command && entry.command.length > 0) ? entry.command.slice() : [entry.id]
        // honor workingDirectory via sh -c (execDetached list form doesn't take cwd)
        if (entry.workingDirectory) {
            cmd = ["sh", "-c", "cd " + JSON.stringify(entry.workingDirectory) + " && exec " +
                   cmd.map(c => JSON.stringify(c)).join(" ")]
        }
        Quickshell.execDetached(cmd)
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", root.stateDir])
        root.rebuildCache()
        root.reindex()
    }

    // ══════════════════════════════════════════════════════════════════════
    //  THE LAUNCHER WINDOW — single FloatingWindow; map it only while open
    //  so Hyprland moves focus IN on show and returns it on hide.
    // ══════════════════════════════════════════════════════════════════════
    FloatingWindow {
        id: launcherWin
        title: "matrix-launcher"
        visible: root.open
        color: "transparent"

        // Keep keyboard focus on the launcher while it's open: Hyprland
        // doesn't move focus to an overlay window on its own, so we use the
        // hyprland focus-grab protocol (same mechanism popups use).
        HyprlandFocusGrab {
            active: root.open
            windows: [launcherWin]
        }

        implicitWidth: theme.cardW
        implicitHeight: theme.cardH

        MouseArea {   // click outside card closes
            anchors.fill: parent
            visible: root.open
            onClicked: root.open = false
        }

        // ── the card ──
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: theme.cardW
            height: theme.cardH
            color: theme.panelBg
            border.color: theme.border
            border.width: 1
            visible: root.open
            scale: root.open ? 1 : 0.96
            opacity: root.open ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: 100 } }

            onVisibleChanged: if (visible) Qt.callLater(() => searchField.forceActiveFocus())

            // HUD corner brackets
            component Arm: Rectangle { color: theme.green; z: 10 }
            Arm { x: -1; y: -1; width: theme.bracket; height: 2 }
            Arm { x: -1; y: -1; width: 2; height: theme.bracket }
            Arm { x: card.width - theme.bracket + 1; y: -1; width: theme.bracket; height: 2 }
            Arm { x: card.width - 1; y: -1; width: 2; height: theme.bracket }
            Arm { x: -1; y: card.height - 1; width: theme.bracket; height: 2 }
            Arm { x: -1; y: card.height - theme.bracket + 1; width: 2; height: theme.bracket }
            Arm { x: card.width - theme.bracket + 1; y: card.height - 1; width: theme.bracket; height: 2 }
            Arm { x: card.width - 1; y: card.height - theme.bracket + 1; width: 2; height: theme.bracket }

            component Label: Text {
                color: theme.dim
                font.family: theme.font
                font.pixelSize: 10
                font.letterSpacing: 2
                font.capitalization: Font.AllUppercase
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // ── header: glyph · caption · mode tabs · count ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        implicitWidth: 22
                        implicitHeight: 22
                        color: "transparent"
                        border.color: theme.green
                        border.width: 1
                        Text {
                            id: glyph
                            anchors.centerIn: parent
                            text: "ク"
                            color: theme.green
                            font.family: theme.cjkFont
                            font.pixelSize: 15
                            font.bold: true
                            transform: Scale { xScale: -1; origin.x: glyph.width / 2 }
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true; shadowColor: theme.green; shadowBlur: 0.6
                                shadowOpacity: 0.9; shadowHorizontalOffset: 0; shadowVerticalOffset: 0; blurMax: 12
                            }
                        }
                    }

                    Label { text: "// " + (root.mode === "apps" ? "run" : "find") }

                    Item { Layout.fillWidth: true }

                    // segmented mode picker (same as the bar's widgets)
                    Rectangle {
                        implicitWidth: tabs.implicitWidth + 2
                        implicitHeight: 26
                        color: "transparent"
                        border.color: theme.border
                        border.width: 1
                        Row {
                            id: tabs
                            anchors.centerIn: parent
                            Repeater {
                                model: [
                                    { id: "apps",  label: "Apps" },
                                    { id: "files", label: "Files" }
                                ]
                                delegate: Rectangle {
                                    id: tab
                                    required property var modelData
                                    readonly property bool active: root.mode === modelData.id
                                    width: tabText.implicitWidth + 24
                                    height: 24
                                    color: active ? theme.green : tabMouse.containsMouse ? theme.dark : "transparent"
                                    Text {
                                        id: tabText
                                        anchors.centerIn: parent
                                        text: tab.modelData.label
                                        color: tab.active ? theme.bg : theme.mid
                                        font.pixelSize: 12
                                        font.family: theme.font
                                        font.bold: tab.active
                                    }
                                    MouseArea {
                                        id: tabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.mode = tab.modelData.id; searchField.forceActiveFocus() }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: root.mode === "apps"
                            ? root.appResults.length + " apps"
                            : (root.fileIndexReady ? root.fileCount.toLocaleString(Qt.locale("en_US"), "f", 0) + " files" : "indexing…")
                        color: theme.dim
                        font.pixelSize: 11
                        font.family: theme.font
                    }
                }

                // ── search field ──
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    color: "transparent"
                    border.color: searchField.activeFocus ? theme.green : theme.border
                    border.width: 1

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 10

                        Text {
                            text: "❯"
                            color: theme.green
                            font.pixelSize: 15
                            font.family: theme.font
                            font.bold: true
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: searchField.implicitHeight
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 14          // clear of the block cursor
                                visible: searchField.text === ""
                                text: root.mode === "apps" ? "launch an app…" : "find a file or text in ~…"
                                color: theme.dim
                                font.pixelSize: 14
                                font.family: theme.font
                            }
                            TextInput {
                                id: searchField
                                anchors.fill: parent
                                color: theme.green
                                selectionColor: theme.dim
                                selectedTextColor: theme.bg
                                font.pixelSize: 14
                                font.family: theme.font
                                clip: true
                                selectByMouse: true
                                cursorDelegate: Rectangle {
                                    width: 8
                                    color: theme.green
                                    visible: searchField.activeFocus
                                    SequentialAnimation on opacity {
                                        running: searchField.activeFocus   // stop when closed (idle CPU)
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 0; duration: 500 }
                                        NumberAnimation { to: 1; duration: 500 }
                                    }
                                }

                                onTextChanged: { root.query = text; root.search() }

                                Keys.onReturnPressed: root.activate()
                                Keys.onEnterPressed: root.activate()
                                Keys.onTabPressed: root.mode = root.mode === "apps" ? "files" : "apps"
                                Keys.onEscapePressed: root.open = false
                                Keys.onDownPressed: root.selIndex = Math.min(root.selIndex + 1, listView.count - 1)
                                Keys.onUpPressed: root.selIndex = Math.max(root.selIndex - 1, 0)
                            }
                        }
                    }
                }

                // ── results list ──
                ListView {
                    id: listView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationEnabled: false
                    currentIndex: root.selIndex
                    highlightFollowsCurrentItem: false
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    model: rowModel
                    reuseItems: true

                    // keep selection valid when the list changes
                    onCountChanged: if (root.selIndex >= count) root.selIndex = Math.max(0, count - 1)

                    ScrollBar.vertical: ScrollBar {
                        policy: listView.contentHeight > listView.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                        contentItem: Rectangle { implicitWidth: 3; color: theme.dim }
                    }

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.selIndex === index
                        readonly property bool isApp: (modelData.key ?? "").startsWith("a:")
                        readonly property bool isContent: !isApp && modelData.kind === "content"

                        width: ListView.view.width - 6
                        height: theme.rowH
                        color: selected ? theme.selBg : rowMouse.containsMouse ? theme.dark : "transparent"
                        border.color: selected ? theme.green : "transparent"
                        border.width: 1

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 12

                            // ── icon: phosphor-tinted, true colour when selected ──
                            Item {
                                Layout.preferredWidth: theme.iconSize
                                Layout.preferredHeight: theme.iconSize

                                Image {
                                    id: appIcon
                                    anchors.fill: parent
                                    source: row.isApp ? (row.modelData.iconUrl ?? "") : ""
                                    sourceSize: Qt.size(theme.iconSize * 2, theme.iconSize * 2)
                                    visible: row.isApp && status === Image.Ready && row.selected
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                }
                                MultiEffect {
                                    anchors.fill: parent
                                    source: appIcon
                                    visible: row.isApp && appIcon.status === Image.Ready && !row.selected
                                    colorization: 1.0
                                    colorizationColor: theme.mid
                                    brightness: 0.05
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !row.isApp || appIcon.status !== Image.Ready
                                    text: row.isApp ? "▫" : (row.isContent ? "≡" : "▸")
                                    color: row.selected ? theme.green : theme.dim
                                    font.pixelSize: theme.iconSize - 8
                                    font.family: theme.font
                                }
                            }

                            // ── name (+ generic name) / path ──
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    Layout.fillWidth: true
                                    text: row.isApp ? (row.modelData.name ?? "?") : (row.modelData.path ?? "").replace(/^\/home\/[^/]+/, "~")
                                    color: row.selected ? theme.green : theme.mid
                                    font.pixelSize: 13
                                    font.family: theme.font
                                    font.bold: row.selected && row.isApp
                                    elide: Text.ElideMiddle
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: row.isApp ? (row.modelData.generic ?? "") : (row.isContent ? (row.modelData.text ?? "").trim() : "")
                                    color: theme.dim
                                    font.pixelSize: 10
                                    font.family: theme.font
                                    elide: Text.ElideRight
                                }
                            }

                            // ── secondary hint (id / line number) ──
                            Text {
                                visible: row.isApp ? row.selected : row.isContent
                                text: row.isApp ? (row.modelData.id ?? "") : (":" + (row.modelData.line ?? ""))
                                color: theme.dim
                                font.pixelSize: 10
                                font.family: theme.font
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selIndex = row.index
                                if (row.isApp) root.launchApp(row.modelData)
                                else root.openPath(row.modelData.path)
                            }
                        }
                    }

                    // empty state
                    Text {
                        anchors.centerIn: parent
                        visible: listView.count === 0
                        text: root.mode === "apps"
                            ? "no matching apps"
                            : root.query.trim() === "" ? "type to search " + root.fileCount.toLocaleString(Qt.locale("en_US"), "f", 0) + " files and their contents"
                            : (nameSearch.busy || contentSearch.busy) ? "searching…" : "no matching files"
                        color: theme.dim
                        font.pixelSize: 12
                        font.family: theme.font
                    }
                }

                // ── footer: hints ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Repeater {
                        model: [root.mode === "apps" ? "↵ launch" : "↵ open", "↑↓ move", "⇥ " + (root.mode === "apps" ? "files" : "apps"), "esc close"]
                        delegate: Text {
                            required property var modelData
                            text: modelData
                            color: theme.dim
                            font.pixelSize: 10
                            font.family: theme.font
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Label { text: root.mode === "apps" ? "// desktop entries" : "// ripgrep + fzf" }
                }
            }
        }
    }
}
