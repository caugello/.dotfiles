// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX AGENT — the OS agent's face and voice (P1: + agentd, the model)
//  Braille bust (smith.json, from scripts/gen-smith.py) over digital rain,
//  a conversation pane, and local commands answered without any model:
//  status · fan · lock · media · volume · kill <pid>. Everything else goes
//  to agentd (agentd/agentd.py: PydanticAI → LiteLLM → local model, tools
//  over MCP), which this window spawns and keeps alive.
//
//  Safety (docs/agent/adr.md): what changes the system goes through
//  requestApproval(): the exact call is rendered here, by code, and runs
//  only on ⏎ / ALLOW. Reversible things (media, volume) run directly.
//
//  Cost: every timer below runs only while the window is open, and the
//  frame timer only while he speaks or a glint sweeps (see README: hidden
//  infinite animations kept the bar redrawing and heated the iGPU).
//
//  Run:     quickshell -d --config matrix-agent
//  Toggle:  qs -c matrix-agent ipc call matrix-agent toggle
//           ... ask <text>   (open and ask)
//           ... alert <id>   (a watcher notification was clicked: agentd/watcher.py)
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

ShellRoot {
    id: root

    // ── persona: the only place the character is named ─────────────────────
    readonly property string agentName: "agent smith"
    readonly property string userName: "Mr. Augello"

    QtObject {
        id: theme
        readonly property color panelBg: "#020A04"   // opaque: the rain must read as his, not the desktop's
        readonly property color bg:      "#020A04"
        readonly property color border:  "#003B00"
        readonly property color green:   "#00FF41"
        readonly property color mid:     "#00B82E"
        readonly property color dim:     "#008F11"
        readonly property color light:   "#66FF8C"
        readonly property color dark:    "#06260D"
        readonly property color amber:   "#FFB000"
        readonly property color red:     "#FF003C"
        readonly property color rainTail: "#08361A"
        readonly property color rainHead: "#1C7A33"
        readonly property string font:   "Source Code Pro"
        readonly property string bustFont: "Adwaita Mono"   // has the braille block
        readonly property int bustPx: 12
        readonly property int lineH: 15
        readonly property int pad: 24
        readonly property int chatW: 470
        readonly property int bracket: 14
    }

    property bool open: false
    property bool greeted: false
    // listening | thinking | speaking — plus a pending approval on top
    property string mode: "listening"
    property var pending: null          // { call, run, id? } — id: an approval agentd waits for

    // ── agentd: spawned here, restarted if it dies; talks JSON lines ───────
    readonly property string venvPython: Quickshell.env("HOME") + "/.local/share/agent/venv/bin/python"
    property bool modelOnline: false
    property string modelName: ""
    Process {
        id: daemon
        command: [root.venvPython, Quickshell.shellDir + "/agentd/agentd.py"]
        running: true
        onExited: { sock.connected = false; root.modelOnline = false; respawn.start() }
    }
    Timer { id: respawn; interval: 5000; onTriggered: daemon.running = true }
    Socket {
        id: sock
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/matrix-agent.sock"
        parser: SplitParser {
            onRead: line => { try { root.onDaemon(JSON.parse(line)) } catch (e) { console.warn("agentd:", e) } }
        }
        onConnectedChanged: {
            if (!connected) root.modelOnline = false
            else if (root.alertId) { root.toDaemon({ type: "alert", id: root.alertId }); root.alertId = "" }
        }
    }
    property string alertId: ""         // a clicked notification, sent once the socket is up
    // (re)connect: cheap, and only while the window is open or a turn is out
    Timer {
        interval: 1500; repeat: true; triggeredOnStart: true
        running: !sock.connected && daemon.running && (root.open || root.mode === "thinking")
        onTriggered: sock.connected = true
    }
    function toDaemon(msg) {
        if (!sock.connected) return false
        sock.write(JSON.stringify(msg) + "\n")
        sock.flush()
        return true
    }
    function onDaemon(m) {
        if (m.type === "status") { root.modelOnline = m.online; root.modelName = m.model }
        else if (m.type === "thinking") root.mode = "thinking"
        else if (m.type === "tool") root.addLog("sys", "→ " + m.call)
        else if (m.type === "approval") {
            root.pending = { call: m.call, id: m.id, run: () => {} }
            root.say(m.question)
        }
        else if (m.type === "done") root.say(m.text)
        else if (m.type === "alert") {
            root.say(m.text)
            if (m.pid) root.offerKill(m.pid, m.comm, m.name)
        }
        else if (m.type === "error") {
            if (root.mode === "thinking") root.mode = "listening"
            root.say(m.message === "busy" ? "One thing at a time."
                   : m.message === "unreachable" ? "The model is unreachable. Local commands still work."
                   : "Something went wrong in the model. It has been logged.")
        }
    }

    IpcHandler {
        target: "matrix-agent"
        function toggle(): void { root.open = !root.open }
        function summon(): void { root.open = true }
        function dismiss(): void { root.open = false }
        function ask(text: string): void { root.open = true; root.submit(text) }
        function alert(id: string): void {
            root.open = true
            if (!root.toDaemon({ type: "alert", id: id })) root.alertId = id
        }
    }

    onOpenChanged: {
        if (open) {
            root.reveal = 0
            revealAnim.restart()
            if (!root.greeted) { root.greeted = true; root.say(root.userName + ". I've been expecting you.") }
        } else {
            root.flushSpeech()
            if (root.pending) root.deny()
        }
    }

    // ══════════════════════════════════════════════════════════════════════
    //  THE BUST — base frame + mouth rows + lens-glint rows, composed in JS.
    //  A frame only re-lays out one Text; it changes only while animating.
    // ══════════════════════════════════════════════════════════════════════
    property var smith: null
    property var revealRank: []         // per cell: when it locks in (0..1)
    FileView {
        path: Quickshell.shellDir + "/smith.json"
        onLoaded: {
            const s = JSON.parse(text())
            const rank = []
            for (let r = 0; r < s.rows; r++) {
                const row = []
                for (let c = 0; c < s.cols; c++) row.push(Math.random() * 0.85 + (r / s.rows) * 0.15)
                rank.push(row)
            }
            root.revealRank = rank
            root.smith = s
            root.resetRain()
        }
    }

    property int mouthFrame: 0          // 0 closed · 1 half · 2 open
    property int glintFrame: -1         // -1 none, else 0..7 across the lenses
    property real reveal: 1             // 0 → 1: the face assembles out of the rain
    NumberAnimation { id: revealAnim; target: root; property: "reveal"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }

    readonly property string glyphs: "01:=*+-<>|ZXVT"
    readonly property string bustText: {
        const s = root.smith
        if (!s) return ""
        const rows = s.base.slice()
        const m = s.mouth[root.mouthFrame]
        for (const r in m) rows[+r] = m[r]
        if (root.glintFrame >= 0) {
            const g = s.glint[root.glintFrame]
            for (const r in g) rows[+r] = g[r]
        }
        if (root.reveal < 1) {
            const t = root.reveal
            for (let r = 0; r < s.rows; r++) {
                let out = ""
                const body = s.body[r], rank = root.revealRank[r], row = rows[r]
                for (let c = 0; c < s.cols; c++) {
                    if (body[c] !== "1" || rank[c] <= t) out += row[c]
                    else if (rank[c] < t + 0.18) out += root.glyphs[(Math.random() * root.glyphs.length) | 0]
                    else out += " "
                }
                rows[r] = out
            }
        }
        return rows.join("\n")
    }

    // ── rain: falls only outside his silhouette, 8 fps, only while open ─────
    property var drops: []
    property string rainTail: ""
    property string rainHead: ""
    function resetRain() {
        const s = root.smith
        if (!s) return
        const d = []
        for (let c = 0; c < s.cols; c++)
            d.push(Math.random() < 0.45 ? { y: -Math.random() * s.rows, len: 4 + Math.random() * 10, v: 0.25 + Math.random() * 0.6 } : null)
        root.drops = d
    }
    function stepRain() {
        const s = root.smith
        if (!s) return
        const tail = [], head = []
        for (let r = 0; r < s.rows; r++) { tail.push([]); head.push([]) }
        for (let c = 0; c < s.cols; c++) {
            const d = root.drops[c]
            for (let r = 0; r < s.rows; r++) { tail[r].push(" "); head[r].push(" ") }
            if (!d) { if (Math.random() < 0.01) root.drops[c] = { y: 0, len: 4 + Math.random() * 10, v: 0.25 + Math.random() * 0.6 }; continue }
            d.y += d.v
            const hy = Math.floor(d.y)
            for (let k = 0; k < d.len; k++) {
                const r = hy - k
                if (r < 0 || r >= s.rows || s.body[r][c] === "1") continue
                const ch = root.glyphs[(Math.random() * root.glyphs.length) | 0]
                if (k === 0) head[r][c] = ch
                else tail[r][c] = ch
            }
            if (hy - d.len > s.rows) root.drops[c] = Math.random() < 0.7 ? { y: 0, len: 4 + Math.random() * 10, v: 0.25 + Math.random() * 0.6 } : null
        }
        root.rainTail = tail.map(r => r.join("")).join("\n")
        root.rainHead = head.map(r => r.join("")).join("\n")
    }
    Timer { interval: 125; repeat: true; running: root.open && root.smith !== null; onTriggered: root.stepRain() }

    // thinking: a glint sweeps every 1.2 s while the model works
    Timer {
        interval: 1200; repeat: true; triggeredOnStart: true
        running: root.open && root.mode === "thinking"
        onTriggered: if (root.glintFrame < 0) root.glintFrame = 0
    }

    // idle: a glint across the lenses now and then
    Timer {
        interval: 9000; repeat: true
        running: root.open && root.mode === "listening"
        onTriggered: if (root.glintFrame < 0) root.glintFrame = 0
    }

    // ══════════════════════════════════════════════════════════════════════
    //  SPEECH — replies type out at ~50 chars/s (whole reply in ~3-4 s) while
    //  the jaw keeps a syllable rhythm; ⏎ on an empty input shows it all now.
    // ══════════════════════════════════════════════════════════════════════
    property var log: []                // [{ who: "you" | "agent" | "sys", text }]
    property var queue: []
    property string speakText: ""
    property int speakIdx: 0
    property int pauseTicks: 0
    property int jawPhase: 0
    readonly property string liveText: root.speakText.slice(0, root.speakIdx)

    function addLog(who, text) { root.log = root.log.concat([{ who: who, text: text }]).slice(-40) }

    function say(text) {
        root.queue = root.queue.concat([text])
        if (root.mode !== "speaking") root.nextLine()
    }
    function nextLine() {
        if (!root.queue.length) { root.mode = "listening"; root.mouthFrame = 0; root.speakText = ""; return }
        root.speakText = root.queue[0]
        root.queue = root.queue.slice(1)
        root.speakIdx = 0; root.pauseTicks = 0; root.jawPhase = 0
        root.mode = "speaking"
        root.glintFrame = 0
    }
    function flushSpeech() {
        if (root.mode === "speaking") root.addLog("agent", root.speakText)
        for (const q of root.queue) root.addLog("agent", q)
        root.queue = []; root.speakText = ""; root.mode = "listening"; root.mouthFrame = 0; root.glintFrame = -1
    }
    function tick() {
        if (root.glintFrame >= 0) root.glintFrame = root.glintFrame + 1 < (root.smith?.glint.length ?? 0) ? root.glintFrame + 1 : -1
        if (root.mode !== "speaking") return
        if (root.pauseTicks > 0) { root.pauseTicks--; root.mouthFrame = 0; return }
        if (root.speakIdx >= root.speakText.length) {
            root.addLog("agent", root.speakText)
            root.speakText = ""
            root.nextLine()
            return
        }
        // 3-4 chars a frame (~45-60/s): any reply is done in ~3-4 s
        const chunk = root.speakText.slice(root.speakIdx, root.speakIdx + (root.speakText.length > 140 ? 4 : 3))
        root.speakIdx += chunk.length
        if (/[.!?]/.test(chunk)) root.pauseTicks = 2
        else if (/[,;:]/.test(chunk)) root.pauseTicks = 1
        // jaw: open, open, shut (~5 syllables/s), wider on vowels
        if (!/[a-z0-9]/i.test(chunk)) { root.mouthFrame = 0; return }
        root.jawPhase = (root.jawPhase + 1) % 3
        root.mouthFrame = root.jawPhase === 2 ? 0 : /[aeiouy]/i.test(chunk) ? 2 : 1
    }
    Timer {
        interval: 66; repeat: true
        running: root.open && (root.mode === "speaking" || root.mode === "thinking" || root.glintFrame >= 0)
        onTriggered: root.tick()
    }

    // ══════════════════════════════════════════════════════════════════════
    //  APPROVAL GATE — the call shown is built here from the parsed request,
    //  never from free text; nothing runs until ALLOW.
    // ══════════════════════════════════════════════════════════════════════
    function requestApproval(call, question, run) {
        root.pending = { call: call, run: run }
        root.say(question)
    }
    function approve() {
        const p = root.pending
        if (!p) return
        root.pending = null
        root.addLog("sys", "✓ " + p.call)
        if (p.id) root.toDaemon({ type: "approve", id: p.id, ok: true })
        p.run()
    }
    function deny() {
        const p = root.pending
        if (!p) return
        root.pending = null
        root.addLog("sys", "✗ " + p.call)
        if (p.id) root.toDaemon({ type: "approve", id: p.id, ok: false })   // he answers the denial himself
        else if (root.open) root.say("As you wish.")
    }

    // ══════════════════════════════════════════════════════════════════════
    //  LOCAL COMMANDS — deterministic, instant, no model (ADR-1)
    // ══════════════════════════════════════════════════════════════════════
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld"))
    readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [root.sink] }

    // never terminated, whatever is asked: they keep the session alive
    readonly property var protectedCmds: ["systemd", "Hyprland", "quickshell", "qs", "Xwayland", "pipewire",
        "pipewire-pulse", "wireplumber", "dbus-daemon", "dbus-broker", "sddm", "login", "sshd", "kitty", "claude"]

    property var statusCb: null
    Process {
        id: statusProc
        command: [Quickshell.shellDir + "/scripts/status.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let st = null
                try { st = JSON.parse(text) } catch (e) {}
                const cb = root.statusCb
                root.statusCb = null
                if (!st) { root.say("I cannot read the system. Something is interfering."); return }
                cb(st)
            }
        }
    }
    function withStatus(cb) {
        root.statusCb = cb
        root.mode = "thinking"
        statusProc.running = true
    }

    property var commCb: null
    property int commPid: 0
    Process {
        id: commProc
        command: ["cat", "/proc/" + root.commPid + "/comm"]
        stdout: StdioCollector { onStreamFinished: { const cb = root.commCb; root.commCb = null; cb(text.trim()) } }
    }

    function pct(v) { return Math.round(v) + " percent" }

    // read the pid's name now, refuse protected ones, then ask. expect: the name
    // the watcher saw; if the pid now belongs to something else, offer nothing.
    // label: what to call it in speech (the watcher's readable name); the card
    // still shows the exact call, pid and kernel name.
    function offerKill(pid, expect, label) {
        if (pid <= 1) { root.say("No."); return }
        root.commPid = pid
        root.commCb = comm => {
            const who = label || comm
            if (!comm) { root.say(expect ? (label || expect) + " has already gone." : "There is no process " + pid + "."); return }
            if (expect && comm !== expect) { root.say((label || expect) + " has already gone. Nothing to end."); return }
            if (root.protectedCmds.includes(comm)) { root.say("No. " + comm + " keeps this system alive."); return }
            root.requestApproval("kill(pid=" + pid + ", cmd=\"" + comm + "\", signal=TERM)",
                label ? "End " + who + "?" : "End " + comm + ", process " + pid + "?",
                () => { Quickshell.execDetached(["kill", "-TERM", String(pid)]); root.say("Done. " + who + " is gone.") })
        }
        commProc.running = true
    }

    readonly property var intents: [
        { re: /^(help|\?|what can you do)/, run: m => root.say(
            "Now, without the model: time, status, fan, lock, play, pause, next, previous, what's playing, " +
            "volume and a number, louder, quieter, mute, kill and a process id. " +
            (root.modelOnline ? "Anything else goes to the model." : "Everything else waits for the model, which is offline.")) },
        { re: /^(what('?s| is) the )?(time|date)( is it)?( now| today)?$|^what time is it|^what day is (it|today)/, run: m => {
            const d = new Date()
            root.say(Qt.formatDateTime(d, "dddd d MMMM, hh:mm") + ".")
        } },
        { re: /(who|what) are you/, run: m => root.say(
            "An agent of this system. I watch it so you don't have to. I act only with your permission.") },
        { re: /\b(status|report|how is (the|my) (system|machine|laptop))\b/, run: m => root.withStatus(st => {
            let s = "CPU " + root.pct(st.cpu) + ". Memory " + root.pct(st.mem) + ". " + st.temp + " degrees."
            if (st.battery >= 0) s += " Battery " + root.pct(st.battery) + (st.batteryState === "Charging" ? ", charging." : ".")
            const top = st.top[0]
            s += (st.temp >= 85 || (top && top.cpu > 80)) ? " Something is wrong. Ask me about the fan." : " Nothing out of the ordinary."
            root.say(s)
        }) },
        { re: /\b(fan|hot|heat|loud|noisy|slow|lag|temperature|cpu)\b/, run: m => root.withStatus(st => {
            const top = st.top[0]
            if (!top) { root.say("Nothing is working hard. " + st.temp + " degrees. The noise is not my doing."); return }
            if (st.temp >= 88 || top.cpu > 50)   // this laptop idles near 80 °C
                root.say(top.cmd + ", process " + top.pid + ", is using " + root.pct(top.cpu) + " of a core. " + st.temp +
                         " degrees. I can end it. Say: kill " + top.pid + ".")
            else
                root.say(st.temp + " degrees, CPU " + root.pct(st.cpu) + ". Nothing alarming. The heaviest is " + top.cmd +
                         " at " + root.pct(top.cpu) + " of a core.")
        }) },
        { re: /\block\b/, run: m => root.requestApproval("lock_screen()", "Lock the screen?", () => {
            root.say("Locking.")
            Qt.callLater(() => { root.open = false; Quickshell.execDetached([Quickshell.env("HOME") + "/.config/quickshell/matrix-lock/lock.sh"]) })
        }) },
        { re: /^kill\s+(\d+)$/, run: m => root.offerKill(parseInt(m[1]), "", "") },
        { re: /(what('?s| is) (playing|this song)|which song|current song)/, run: m => {
            const p = root.player
            if (!p) { root.say("Nothing is playing. Silence suits me."); return }
            root.say((p.trackTitle || "An untitled track") + (p.trackArtist ? ", by " + p.trackArtist : "") + ". " + (p.isPlaying ? "Playing." : "Paused."))
        } },
        { re: /^(play|pause|resume|stop)( (the )?(music|song|it))?$/, run: m => {
            const p = root.player
            if (!p) { root.say("Nothing is playing. Silence suits me."); return }
            const wantPlay = m[1] === "play" || m[1] === "resume"
            if (wantPlay !== p.isPlaying) p.togglePlaying()
            root.say(wantPlay ? "Resumed." : "Paused.")
        } },
        { re: /^(next|skip)( (track|song))?$/, run: m => { if (root.player?.canGoNext) { root.player.next(); root.say("Next.") } else root.say("There is no next.") } },
        { re: /^(previous|prev|back)( (track|song))?$/, run: m => { if (root.player?.canGoPrevious) { root.player.previous(); root.say("Again.") } else root.say("There is no going back.") } },
        { re: /^(set )?(the )?volume( to)? (\d{1,3})%?$/, run: m => {
            const v = Math.max(0, Math.min(100, parseInt(m[4])))
            if (!root.sink?.audio) { root.say("I cannot find the speakers."); return }
            root.sink.audio.muted = false
            root.sink.audio.volume = v / 100
            root.say("Volume " + root.pct(v) + ".")
        } },
        { re: /^(louder|volume up|quieter|softer|volume down)$/, run: m => {
            const a = root.sink?.audio
            if (!a) { root.say("I cannot find the speakers."); return }
            const up = m[1] === "louder" || m[1] === "volume up"
            a.volume = Math.max(0, Math.min(1, a.volume + (up ? 0.1 : -0.1)))
            root.say("Volume " + root.pct(a.volume * 100) + ".")
        } },
        { re: /^(mute|unmute)$/, run: m => {
            const a = root.sink?.audio
            if (!a) { root.say("I cannot find the speakers."); return }
            a.muted = m[1] === "mute"
            root.say(a.muted ? "Silence." : "Sound restored.")
        } },
    ]

    function submit(raw) {
        const text = (raw || "").trim()
        if (!text) return
        if (root.pending) { root.deny() }
        root.flushSpeech()
        root.addLog("you", text)
        const q = text.toLowerCase().replace(/[.!?]+$/, "")
        for (const it of root.intents) {
            const m = q.match(it.re)
            if (m) { it.run(m); return }
        }
        if (root.modelOnline && root.toDaemon({ type: "ask", text: text })) { root.mode = "thinking"; return }
        root.say("That requires the model, and it is offline. Type help for what I can do now.")
    }

    FontMetrics { id: fm; font.family: theme.bustFont; font.pixelSize: theme.bustPx }
    readonly property real cellW: fm.advanceWidth("⠿")
    readonly property int bustW: Math.ceil(root.cellW * (root.smith?.cols ?? 80))
    readonly property int bustH: theme.lineH * (root.smith?.rows ?? 34)

    // ══════════════════════════════════════════════════════════════════════
    //  THE WINDOW
    // ══════════════════════════════════════════════════════════════════════
    FloatingWindow {
        id: win
        title: "matrix-agent"
        visible: root.open
        color: "transparent"
        implicitWidth: card.width
        implicitHeight: card.height

        HyprlandFocusGrab { active: root.open; windows: [win] }

        Rectangle {
            id: card
            width: theme.pad * 3 + root.bustW + theme.chatW + 1
            height: theme.pad * 2 + 36 + root.bustH + 34
            color: theme.panelBg
            border.color: theme.border
            border.width: 1

            component Arm: Rectangle { color: theme.green; z: 10 }
            // HUD corner brackets (inside the card: the window clips anything outside)
            Arm { x: 0; y: 0; width: theme.bracket; height: 2 }
            Arm { x: 0; y: 0; width: 2; height: theme.bracket }
            Arm { x: card.width - theme.bracket; y: 0; width: theme.bracket; height: 2 }
            Arm { x: card.width - 2; y: 0; width: 2; height: theme.bracket }
            Arm { x: 0; y: card.height - 2; width: theme.bracket; height: 2 }
            Arm { x: 0; y: card.height - theme.bracket; width: 2; height: theme.bracket }
            Arm { x: card.width - theme.bracket; y: card.height - 2; width: theme.bracket; height: 2 }
            Arm { x: card.width - 2; y: card.height - theme.bracket; width: 2; height: theme.bracket }

            component Caption: Text {
                color: theme.dim
                font.family: theme.font
                font.pixelSize: 10
                font.letterSpacing: 2
                font.capitalization: Font.AllUppercase
            }
            component Mono: Text {
                font.family: theme.font
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }

            // ── header ──
            RowLayout {
                x: theme.pad; y: theme.pad
                width: card.width - theme.pad * 2
                Caption { text: "// " + root.agentName + " · local" }
                Item { Layout.fillWidth: true }
                Rectangle {
                    implicitWidth: stateText.implicitWidth + 16
                    implicitHeight: 20
                    color: "transparent"
                    border.width: 1
                    border.color: stateText.color
                    Text {
                        id: stateText
                        anchors.centerIn: parent
                        font.family: theme.font
                        font.pixelSize: 10
                        font.letterSpacing: 2
                        text: root.pending ? "AWAITING APPROVAL"
                            : root.mode === "thinking" ? "PROCESSING"
                            : root.mode === "speaking" ? "SPEAKING" : "LISTENING"
                        color: root.pending ? theme.amber : root.mode === "listening" ? theme.dim : theme.green
                    }
                }
            }

            // ── bust over rain ──
            Item {
                id: bust
                x: theme.pad
                y: theme.pad + 36
                width: root.bustW
                height: root.bustH
                component Layer: Text {
                    anchors.fill: parent
                    font.family: theme.bustFont
                    font.pixelSize: theme.bustPx
                    lineHeightMode: Text.FixedHeight
                    lineHeight: theme.lineH
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                }
                Layer { text: root.rainTail; color: theme.rainTail }
                Layer { text: root.rainHead; color: theme.rainHead }
                Layer { text: root.bustText; color: root.pending ? theme.light : theme.green; font.bold: true }   // bold braille = fuller dots
            }
            Caption {
                x: theme.pad
                y: bust.y + bust.height + 12
                text: (root.modelOnline ? "model online · " + root.modelName : "model offline · local commands only")
                      + " · changes ask first"
                color: root.modelOnline ? theme.dim : theme.border
            }

            // divider
            Rectangle { x: theme.pad * 2 + root.bustW; y: theme.pad + 36; width: 1; height: root.bustH + 22; color: theme.border }

            // ── conversation ──
            ColumnLayout {
                x: theme.pad * 3 + root.bustW + 1
                y: theme.pad + 36
                width: theme.chatW - theme.pad
                height: root.bustH + 22
                spacing: 10

                Caption { text: "// conversation" }

                ListView {
                    id: logView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    model: root.log.length + (root.mode === "speaking" ? 1 : 0)
                    onCountChanged: Qt.callLater(positionViewAtEnd)
                    onHeightChanged: positionViewAtEnd()
                    delegate: RowLayout {
                        required property int index
                        readonly property bool live: index >= root.log.length
                        readonly property var entry: live ? { who: "agent", text: root.liveText + "▌" } : root.log[index]
                        width: logView.width
                        spacing: 10
                        Mono {
                            Layout.preferredWidth: 46
                            Layout.alignment: Qt.AlignTop
                            text: parent.entry.who === "you" ? "you" : parent.entry.who === "sys" ? "" : "smith"
                            color: parent.entry.who === "you" ? theme.dim : theme.green
                            font.bold: parent.entry.who === "agent"
                        }
                        Mono {
                            Layout.fillWidth: true
                            text: parent.entry.text
                            color: parent.entry.who === "you" ? theme.light
                                 : parent.entry.who === "sys" ? (parent.entry.text.startsWith("✗") ? theme.red : theme.dim)
                                 : theme.mid
                        }
                    }
                    onContentHeightChanged: positionViewAtEnd()
                }

                // approval: the exact call, rendered by code
                Rectangle {
                    visible: root.pending !== null
                    Layout.fillWidth: true
                    implicitHeight: approvalCol.implicitHeight + 20
                    color: Qt.rgba(1, 0.69, 0, 0.06)
                    border.color: theme.amber
                    border.width: 1
                    ColumnLayout {
                        id: approvalCol
                        x: 10; y: 10
                        width: parent.width - 20
                        spacing: 8
                        Caption { text: "// requests permission"; color: theme.amber }
                        Mono { Layout.fillWidth: true; text: root.pending?.call ?? ""; color: theme.amber; font.bold: true }
                        RowLayout {
                            spacing: 8
                            component Btn: Rectangle {
                                id: btn
                                property string label
                                property color tint
                                signal clicked()
                                implicitWidth: btnText.implicitWidth + 24
                                implicitHeight: 28
                                color: btnMouse.containsMouse ? Qt.rgba(tint.r, tint.g, tint.b, 0.15) : "transparent"
                                border.color: tint
                                border.width: 1
                                Text { id: btnText; anchors.centerIn: parent; text: btn.label; color: btn.tint; font.family: theme.font; font.pixelSize: 12 }
                                MouseArea { id: btnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
                            }
                            Btn { label: "ALLOW  ⏎"; tint: theme.green; onClicked: root.approve() }
                            Btn { label: "DENY  esc"; tint: theme.red; onClicked: root.deny() }
                        }
                    }
                }

                // input
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    color: "transparent"
                    border.color: input.activeFocus ? theme.dim : theme.border
                    border.width: 1
                    Text {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        text: root.pending ? "⏎ allow · esc deny" : "speak.  (help)"
                        color: theme.border
                        font.family: theme.font; font.pixelSize: 12
                        visible: input.text === ""
                    }
                    TextInput {
                        id: input
                        x: 10; width: parent.width - 20
                        anchors.verticalCenter: parent.verticalCenter
                        color: theme.green
                        selectionColor: theme.dim
                        font.family: theme.font; font.pixelSize: 12
                        clip: true
                        focus: true
                        function accept() {
                            if (root.pending && input.text === "") { root.approve(); return }
                            if (input.text === "" && root.mode === "speaking") { root.flushSpeech(); return }
                            root.submit(input.text)
                            input.text = ""
                        }
                        Keys.onReturnPressed: accept()
                        Keys.onEnterPressed: accept()
                        Keys.onEscapePressed: {
                            if (root.pending) root.deny()
                            else if (root.mode === "thinking") root.toDaemon({ type: "cancel" })
                            else root.open = false
                        }
                    }
                }
            }

            onVisibleChanged: if (visible) Qt.callLater(() => input.forceActiveFocus())
        }
    }
}
