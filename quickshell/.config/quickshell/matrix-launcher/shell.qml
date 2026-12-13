// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX LAUNCHER — quickshell floating app launcher
//  HUD card (same look as matrix-bar's widgets): search + app list + file
//  search (fzf/ripgrep). Phosphor palette, corner brackets, mono font.
//
//  App list is cached as plain JS objects (rebuilt when DesktopEntries change)
//  so search/filtering never touches QObjects on the keystroke path.
//  File search: file index built with rg --files (cached); queries are fuzzy
//  scored in JS with an fzf fallback for hard queries; content search runs
//  ripgrep on demand (debounced) and shows path:line: match snippets.
//
//  Run standalone:  quickshell -d --config matrix-launcher
//  Toggle via IPC:  qs ipc call matrix-launcher toggle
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

    onOpenChanged: if (!open) { query = ""; searchField.text = ""; selIndex = 0; contentResults = []; contentDone = false; contentSearching = false; fzfResults = []; fzfDone = false }

    // ── IPC: toggle / open / close from a keybind or the bar ──────────────
    IpcHandler {
        target: "matrix-launcher"

        function toggle(): void { root.open = !root.open }
        function show(): void   { root.open = true }
        function hide(): void   { root.open = false }
        function isOpen(): bool { return root.open }
    }

    // ══════════════════════════════════════════════════════════════════════
    //  APP CACHE — plain JS objects, rebuilt (debounced) whenever the
    //  DesktopEntries model changes. Searching/filtering then runs over
    //  cheap JS data instead of QObjects → no lag while typing.
    // ══════════════════════════════════════════════════════════════════════
    property var appCache: []          // [{id,name,generic,keywords,icon,iconUrl,command,workingDirectory}]
    property bool cacheReady: false

    function rebuildCache() {
        const out = []
        const entries = DesktopEntries.applications.values ?? []
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i]
            if (!e || e.noDisplay) continue
            let iconUrl = ""
            if (e.icon) {
                // theme icon → resolvable image:// URL; absolute path → use as-is
                iconUrl = Quickshell.iconPath(e.icon, true) ||
                          (e.icon.startsWith("/") ? e.icon : "")
            }
            out.push({
                id:               e.id ?? "",
                name:             e.name ?? "",
                generic:          e.genericName ?? "",
                keywords:         e.keywords ?? [],
                icon:             e.icon ?? "",
                iconUrl:          iconUrl,
                command:          e.command ?? [],
                workingDirectory: e.workingDirectory ?? ""
            })
        }
        root.appCache = out
        root.cacheReady = true
    }

    Timer {
        id: cacheTimer
        interval: 250          // debounce: entries load one-by-one on cold start
        onTriggered: root.rebuildCache()
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { cacheTimer.restart() }
    }

    Component.onCompleted: { root.rebuildCache(); root.refreshFileIndex() }

    // ── search over the cache (pure JS, instant) ──────────────────────────
    // Scoring: name-prefix > name-contains > generic > keyword > id.
    // Results sorted by score, capped for UI sanity.
    property var filteredApps: {
        const q = root.query.trim().toLowerCase()
        const src = root.appCache
        if (!q) return src.slice(0, 200)

        const scored = []
        for (let i = 0; i < src.length; i++) {
            const a = src[i]
            const name = a.name.toLowerCase()
            let score = 0
            if (name.startsWith(q))       score = 100
            else if (name.includes(q))    score = 70
            else if (a.generic.toLowerCase().includes(q)) score = 50
            else if (a.id.toLowerCase().includes(q))      score = 30
            else {
                for (let k = 0; k < a.keywords.length; k++) {
                    if ((a.keywords[k] ?? "").toLowerCase().includes(q)) { score = 20; break }
                }
            }
            if (score > 0) scored.push({ app: a, score: score })
        }
        scored.sort((x, y) => y.score - x.score)
        const out = []
        for (let i = 0; i < Math.min(scored.length, 200); i++) out.push(scored[i].app)
        return out
    }

    // ══════════════════════════════════════════════════════════════════════
    //  FILE SEARCH — ripgrep-powered, fzf-style scoring
    //
    //   • file index: `rg --files --follow ~` (respects .gitignore, ~29k
    //     entries, <100 ms) cached as a plain JS array; refreshed when the
    //     launcher opens and on a long timer.
    //   • filename search: fuzzy scoring in JS (subsequence match with
    //     bonuses for filename/basename matches and short paths); falls
    //     back to `fzf --filter` for queries JS can't score.
    //   • content search: `rg --fixed-strings --line-number` on the whole
    //     home dir, debounced; results show path:line with the match.
    // ══════════════════════════════════════════════════════════════════════
    property var fileList: []          // ["/abs/path", ...]
    property bool fileIndexReady: false
    property var contentResults: []    // [{file, line, text}]
    property bool contentSearching: false
    property bool contentDone: false

    Process {
        id: fileIndexProc
        command: ["rg", "--files", "--follow", "/home/caugello"]
        stdout: StdioCollector { id: fileIndexCollector }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 || exitCode === null) {
                const txt = fileIndexCollector.text ?? ""
                if (txt.length > 0) {
                    root.fileList = txt.split("\n").filter(l => l.length > 0)
                    root.fileIndexReady = true
                }
            }
        }
    }

    Process {
        id: contentProc
        stdout: StdioCollector { id: contentCollector }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 || exitCode === null) {
                const txt = contentCollector.text ?? ""
                const out = []
                const lines = txt.split("\n")
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i]
                    if (!l) continue
                    // format: path:line:text
                    const c1 = l.indexOf(":")
                    const c2 = l.indexOf(":", c1 + 1)
                    if (c1 < 0 || c2 < 0) continue
                    out.push({ file: l.slice(0, c1), line: l.slice(c1 + 1, c2), text: l.slice(c2 + 1) })
                }
                root.contentResults = out.slice(0, 150)
            } else {
                root.contentResults = []
            }
            root.contentSearching = false
            root.contentDone = true
        }
    }

    Process {
        id: fzfProc
        stdout: StdioCollector { id: fzfCollector }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 || exitCode === null) {
                const txt = fzfCollector.text ?? ""
                root.fzfResults = txt.split("\n").filter(l => l.length > 0).slice(0, 150)
            } else {
                root.fzfResults = []
            }
            root.fzfDone = true
        }
    }

    property var fzfResults: []
    property bool fzfDone: false

    function runContentSearch(q) {
        if (!q || q.length < 2) {
            root.contentResults = []
            root.contentSearching = false
            root.contentDone = false
            return
        }
        root.contentSearching = true
        root.contentDone = false
        contentProc.exec([
            "rg", "--fixed-strings", "--line-number",
            "--max-columns", "100", "--max-count", "1",
            "--no-messages",
            "--", q, "/home/caugello"
        ])
    }

    function runFzf(q) {
        root.fzfDone = false
        if (!q || q.length < 2) {
            root.fzfResults = []
            root.fzfDone = true
            return
        }
        // fzf ranks the whole index itself (rg inside the shell pipes to fzf,
        // so no QML stdin plumbing needed). ~30 ms for 29k files.
        // queries starting with "-" break fzf's arg parsing — skip fzf then.
        if (q.startsWith("-")) { root.fzfDone = true; return }
        // shell-safe single-quote escaping so spaces/quotes survive sh -c
        const sq = "'" + q.replace(/'/g, "'\\''") + "'"
        fzfProc.exec(["sh", "-c", "rg --files --follow /home/caugello | fzf --filter " + sq])
    }

    // debounced content search while typing in files mode
    Timer {
        id: contentTimer
        interval: 220
        onTriggered: root.runContentSearch(root.query.trim())
    }

    // debounced fzf ranking pass (fzf's fuzzy scoring beats the JS approximation)
    Timer {
        id: fzfTimer
        interval: 260
        onTriggered: root.runFzf(root.query.trim())
    }

    function refreshFileIndex() {
        if (!root.fileIndexReady) fileIndexProc.running = true
    }

    function resultCount(): int {
        return root.mode === "apps" ? root.filteredApps.length : root.fileRows.length
    }

    // start a fresh search when entering files mode
    onModeChanged: {
        if (mode === "files") {
            refreshFileIndex()
            contentTimer.restart()
            fzfTimer.restart()
        }
    }

    // periodic refresh while the launcher is open (files change often)
    Timer {
        interval: 300000   // 5 min
        running: root.open
        repeat: true
        onTriggered: root.refreshFileIndex()
    }

    // ── filename fuzzy scoring (JS, instant for the common case) ──
    // Subsequence match (like fzf): every query char must appear in order.
    // Bonuses: contiguous match, match starting at basename, short paths.
    function scoreFile(path, q) {
        if (!q) return 0
        const lower = path.toLowerCase()
        let score = 0
        // contiguous substring first (best signal)
        const idx = lower.indexOf(q)
        if (idx >= 0) {
            score = 1000 - Math.min(idx, 500)          // earlier match = better
            const base = lower.lastIndexOf("/") + 1
            if (idx >= base) score += 400               // match inside filename
            if (idx === base) score += 100             // match at basename start
            score += Math.max(0, 200 - (path.length - base))  // shorter filename
            return score
        }
        // subsequence match (fzf-style)
        let qi = 0, gaps = 0, lastPos = -1
        for (let i = 0; i < lower.length && qi < q.length; i++) {
            if (lower[i] === q[qi]) {
                if (lastPos >= 0) gaps += i - lastPos - 1
                lastPos = i
                qi++
            }
        }
        if (qi < q.length) return 0                    // no match
        score = 300 - Math.min(gaps, 200)              // tighter match = better
        const base = lower.lastIndexOf("/") + 1
        if (lastPos >= base) score += 150
        return score
    }

    property var filteredFiles: {
        const q = root.query.trim().toLowerCase()
        const src = root.fileList
        if (!q) return src.slice(0, 200)
        const scored = []
        for (let i = 0; i < src.length; i++) {
            const s = root.scoreFile(src[i], q)
            if (s > 0) scored.push({ p: src[i], s: s })
        }
        scored.sort((a, b) => b.s - a.s)
        const out = []
        for (let i = 0; i < Math.min(scored.length, 150); i++) out.push(scored[i].p)
        return out
    }

    // files-mode list = filename matches + content matches (sectioned).
    // fzf results (when available) take precedence over JS-scored names.
    property var fileRows: {
        const out = []
        let names = root.filteredFiles
        if (root.query.trim().length >= 2 && root.fzfDone && root.fzfResults.length > 0) {
            // merge: fzf-ranked first, then JS-only extras not already present
            const seen = {}
            for (let i = 0; i < root.fzfResults.length; i++) {
                if (!seen[root.fzfResults[i]]) { seen[root.fzfResults[i]] = true; out.push({ kind: "file", path: root.fzfResults[i], line: "", text: "" }) }
            }
            for (let i = 0; i < names.length; i++) {
                if (!seen[names[i]]) { seen[names[i]] = true; out.push({ kind: "file", path: names[i], line: "", text: "" }) }
            }
        } else {
            for (let i = 0; i < names.length; i++) out.push({ kind: "file", path: names[i], line: "", text: "" })
        }
        if (root.contentDone) {
            for (let i = 0; i < root.contentResults.length; i++) {
                const c = root.contentResults[i]
                out.push({ kind: "content", path: c.file, line: c.line, text: c.text })
            }
        }
        return out
    }

    function openPath(p) {
        if (!p) return
        root.open = false
        Quickshell.execDetached(["xdg-open", p])
    }

    function launchApp(entry) {
        if (!entry) return
        root.open = false
        let cmd = (entry.command && entry.command.length > 0)
            ? entry.command.slice()
            : [entry.id]
        // honor workingDirectory via sh -c (execDetached list form doesn't take cwd)
        if (entry.workingDirectory) {
            cmd = ["sh", "-c", "cd " + JSON.stringify(entry.workingDirectory) + " && exec " +
                   cmd.map(c => JSON.stringify(c)).join(" ")]
        }
        Quickshell.execDetached(cmd)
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
                                        onClicked: { root.mode = tab.modelData.id; root.selIndex = 0; searchField.forceActiveFocus() }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: root.mode === "apps"
                            ? root.filteredApps.length + " apps"
                            : (root.fileIndexReady ? root.fileList.length + " files" : "indexing…")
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
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 0; duration: 500 }
                                        NumberAnimation { to: 1; duration: 500 }
                                    }
                                }

                                onTextChanged: {
                                    root.query = text
                                    root.selIndex = 0
                                    if (root.mode === "files") {
                                        contentTimer.restart()
                                        fzfTimer.restart()
                                    }
                                }

                                Keys.onReturnPressed: {
                                    if (root.mode === "apps") {
                                        root.launchApp(root.filteredApps[root.selIndex])
                                    } else {
                                        const row = root.fileRows[root.selIndex]
                                        if (row) root.openPath(row.path)
                                    }
                                }
                                Keys.onTabPressed: { root.mode = root.mode === "apps" ? "files" : "apps"; root.selIndex = 0 }
                                Keys.onEscapePressed: root.open = false
                                Keys.onDownPressed: root.selIndex = Math.min(root.selIndex + 1, resultCount() - 1)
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

                    model: root.mode === "apps" ? root.filteredApps : root.fileRows

                    // keep selection valid when the list changes
                    onCountChanged: if (root.selIndex >= count) root.selIndex = Math.max(0, count - 1)

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle { implicitWidth: 3; color: theme.dim }
                    }

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.selIndex === index
                        readonly property bool isApp: root.mode === "apps"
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
                                    text: row.isApp ? (row.modelData.name ?? "?") : row.modelData.path.replace(/^\/home\/[^/]+/, "~")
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
                            : (root.fileIndexReady ? (root.contentSearching ? "searching…" : "no matching files") : "indexing files…")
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
