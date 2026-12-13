// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX GREETER — quickshell greeter for greetd (run under cage)
//  greetd config: command = "cage -d -- quickshell --config matrix-greeter"
//  NOTE: cage does NOT support wlr-layer-shell — must use a plain Window,
//  not PanelWindow/WlrLayershell (that was why the greeter died on boot).
//  Look matches matrix-lock: code rain, glowing clock, HUD card, password
//  echoed as katakana. The greetd logic below is unchanged from the version
//  that has been logging in reliably; only the UI and auto-session-start changed.
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd
import Quickshell.Io
import QtQuick.Effects

ShellRoot {
    id: root

    // ── theme (matrix-bar HUD palette) ─────────────────────────────────────
    QtObject {
        id: theme
        readonly property color bg:       "#020A04"
        readonly property color panelBg:  Qt.rgba(2 / 255, 10 / 255, 4 / 255, 0.90)
        readonly property color border:   "#003B00"
        readonly property color green:    "#00FF41"
        readonly property color mid:      "#00B82E"
        readonly property color dim:      "#008F11"
        readonly property color light:    "#66FF8C"
        readonly property color dark:     "#06260D"
        readonly property color red:      "#FF003C"
        readonly property string font:    "Source Code Pro"
        readonly property string cjkFont: "Noto Sans CJK JP"
        readonly property int   bracket:  14
        readonly property string katakana: "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ"
    }

    // ── greetd state ───────────────────────────────────────────────────────
    readonly property bool greetdAvailable: Greetd.available
    readonly property bool authenticating: Greetd.state === GreetdState.Authenticating
    property string errorMsg: ""   // NOT readonly: we assign error text below

    // Displayed login name. Pre-filled from the environment (the user who
    // configured the greeter); updated by greetd once a session is created.
    // Override with:  MATRIX_GREETER_USER=someone  in the launch environment.
    property string username: ""
    property bool showPassword: false
    // Guard: launchDesktop() may be triggered by both onStateChanged()
    // (ReadyToLaunch) and onReadyToLaunch() — greetd rejects a second
    // launch() call with "state is not currently ReadyToLaunch".
    property bool sessionLaunched: false
    // true only between greetd's "secret" auth_message and our respond():
    // responding outside that window is rejected and would eat the password
    property bool awaitingResponse: false

    Component.onCompleted: {
        const envUser = Quickshell.env("MATRIX_GREETER_USER")
        if (envUser && envUser.length > 0) {
            root.username = envUser
        } else {
            const who = Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
            // The greeter runs under the greetd service account; never try
            // to log that one in interactively (PAM rejects it).
            if (who.length > 0 && who !== "greetd") root.username = who
        }
        // Start the greetd session right away so the password field is live
        // immediately (no LOGIN click). attemptLogin() still covers every
        // other state, so a failure here just means Enter starts it instead.
        Qt.callLater(() => {
            if (greetdAvailable && root.username && Greetd.state === GreetdState.Inactive)
                Greetd.createSession(root.username)
        })
    }

    // katakana noise shown instead of the password (one glyph per char)
    property string mask: ""
    property int failures: 0

    // PAM messages arrive via authMessage; failures via authFailure
    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) {
                root.errorMsg = message
            }
            if (responseRequired) {
                root.awaitingResponse = true
                // greetd is asking for input right now — make sure we get keys
                passwordInput.forceActiveFocus()
            }
        }
        function onAuthFailure(message) {
            root.errorMsg = message || "Authentication failed"
            root.failures++
            passwordInput.clear()
            passwordInput.forceActiveFocus()
        }
        function onStateChanged() {
            // a failed/cancelled attempt drops greetd back to Inactive:
            // re-arm a session right away so the next Enter is answered at once
            if (Greetd.state === GreetdState.Inactive && !root.sessionLaunched) {
                root.awaitingResponse = false
                Qt.callLater(() => {
                    if (Greetd.state === GreetdState.Inactive && root.username && !root.sessionLaunched)
                        Greetd.createSession(root.username)
                })
            }
            if (Greetd.state === GreetdState.Authenticating) {
                passwordInput.forceActiveFocus()
            }
            // Auth succeeded: greetd now sits in ReadyToLaunch and waits
            // for the greeter to launch the session. Without this we just
            // hang until greetd kills us ("greeter exited without creating
            // a session").
            if (Greetd.state === GreetdState.ReadyToLaunch) {
                launchDesktop()
            }
        }
        function onReadyToLaunch() {
            launchDesktop()
        }
        function onUserChanged() {
            // greetd tells us who it authenticated — reflect that in the UI.
            if (Greetd.user && Greetd.user.length > 0) root.username = Greetd.user
        }
        function onError(error) {
            root.errorMsg = error || "greetd error"
        }
    }

    function launchDesktop() {
        if (root.sessionLaunched) return
        root.sessionLaunched = true
        // Launch Hyprland through uwsm-app so the session gets a proper
        // managed systemd scope (XDG_SESSION_TYPE, portals, env).
        //
        // NOTE: NO `su` here. greetd's session worker already setuid's to
        // the authenticated user before exec'ing this command (journal:
        // "FAILED SU ... ruser=caugello" — the old `su - caugello -c` was
        // re-prompting for a password at an invisible prompt under cage,
        // which killed the session: "greeter exited without creating a
        // session"). Just exec the session directly.
        // quit=true: exit quickshell as soon as greetd acknowledges the
        // launch. greetd then starts the session immediately (it sees the
        // greeter exit via SIGCHLD). With quit=false the greeter lingered
        // and greetd's 5s "patience" alarm delayed the session by 5s.
        Greetd.launch([
            "/usr/bin/uwsm-app", "--", "/usr/bin/start-hyprland"
        ], [], true)
    }

    // Submit happens ONLY from an explicit action (Enter / LOGIN click).
    // The old onPasswordChanged auto-submit sent the password after 100ms
    // of the first keystroke — i.e. a 1-char "password" — which failed auth
    // and reset the field while the user was still typing.
    function submit() {
        if (!greetdAvailable) return
        if (Greetd.state !== GreetdState.Authenticating || !root.awaitingResponse) {
            // session not up yet / greetd hasn't asked yet — poll until it does
            submitRetry.restart()
            return
        }
        submitRetry.stop()
        submitRetry.tries = 0
        if (passwordInput.text.length === 0) return
        root.awaitingResponse = false
        Greetd.respond(passwordInput.text)
        passwordInput.clear()
    }

    function attemptLogin() {
        if (!greetdAvailable) return
        if (Greetd.state === GreetdState.Inactive) {
            Greetd.createSession(username)
        }
        passwordInput.forceActiveFocus()
        submit()
    }

    Timer {
        id: submitRetry
        interval: 100
        repeat: true
        property int tries: 0
        onTriggered: {
            if (Greetd.state === GreetdState.Authenticating && root.awaitingResponse) {
                stop()
                submit()
            } else if (Greetd.state === GreetdState.ReadyToLaunch) {
                // auth already finished while we were polling
                stop()
                launchDesktop()
            } else if (++tries > 100) {
                stop()
                root.errorMsg = "greetd did not start the session (state: "
                    + Greetd.state.toString(GreetdState) + ")"
            }
        }
    }

    // hostname for the footer
    FileView { id: hostFile; path: "/etc/hostname" }

    // ── window (plain XDG toplevel — cage has no layer-shell) ─────────────
    FloatingWindow {
        id: greeterWindow
        title: "Matrix Greeter"
        implicitWidth: 1280
        implicitHeight: 800
        color: "#000000"
        maximized: true
        visible: true

        SystemClock { id: clock; precision: SystemClock.Seconds }

        component Glow: MultiEffect {
            property color tint: theme.green
            shadowEnabled: true; shadowColor: tint; shadowBlur: 0.7; shadowOpacity: 0.85
            shadowHorizontalOffset: 0; shadowVerticalOffset: 0; blurMax: 32; autoPaddingEnabled: true
        }

        Rain { anchors.fill: parent; opacity: 0.55 }

        // vignette so the centre reads
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, 0.55) }
                GradientStop { position: 0.65; color: Qt.rgba(0, 0, 0, 0.55) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 18

            // ── clock ──
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 0
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 0
                    Text {
                        text: Qt.formatTime(clock.date, "HH:mm")
                        color: theme.green
                        font.family: theme.font
                        font.pixelSize: 132
                        font.bold: true
                        font.letterSpacing: -4
                        layer.enabled: true
                        layer.effect: Glow {}
                    }
                    Text {
                        text: ":" + Qt.formatTime(clock.date, "ss")
                        color: theme.dim
                        font.family: theme.font
                        font.pixelSize: 44
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: 22
                    }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(clock.date, "dddd // dd.MM.yyyy").toUpperCase()
                    color: theme.light
                    font.family: theme.font
                    font.pixelSize: 16
                    font.bold: true
                    font.letterSpacing: 3
                }
            }

            // ── typed line ──
            Text {
                id: knock
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                readonly property string full: "knock, knock, " + (root.username || "neo") + "."
                property int shown: 0
                property bool cursorOn: true
                text: full.slice(0, shown) + (cursorOn ? "▌" : " ")
                color: theme.mid
                font.family: theme.font
                font.pixelSize: 15
                Timer { interval: 85; running: knock.shown < knock.full.length; repeat: true; onTriggered: knock.shown++ }
                Timer { interval: 530; running: true; repeat: true; onTriggered: knock.cursorOn = !knock.cursorOn }
            }

            // ── login card ──
            Rectangle {
                id: card
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 10
                implicitWidth: 440
                implicitHeight: cardCol.implicitHeight + 36
                color: theme.panelBg
                border.color: theme.border
                border.width: 1
                readonly property color accent: root.errorMsg.length > 0 ? theme.red : theme.green

                transform: Translate { id: shake }
                SequentialAnimation {
                    id: shakeAnim
                    loops: 2
                    NumberAnimation { target: shake; property: "x"; to: -10; duration: 40 }
                    NumberAnimation { target: shake; property: "x"; to: 10; duration: 80 }
                    NumberAnimation { target: shake; property: "x"; to: 0; duration: 40 }
                }
                Connections {
                    target: root
                    function onFailuresChanged() { shakeAnim.start() }
                }

                component Arm: Rectangle { color: card.accent; z: 10 }
                Arm { x: -1; y: -1; width: theme.bracket; height: 2 }
                Arm { x: -1; y: -1; width: 2; height: theme.bracket }
                Arm { x: card.width - theme.bracket + 1; y: -1; width: theme.bracket; height: 2 }
                Arm { x: card.width - 1; y: -1; width: 2; height: theme.bracket }
                Arm { x: -1; y: card.height - 1; width: theme.bracket; height: 2 }
                Arm { x: -1; y: card.height - theme.bracket + 1; width: 2; height: theme.bracket }
                Arm { x: card.width - theme.bracket + 1; y: card.height - 1; width: theme.bracket; height: 2 }
                Arm { x: card.width - 1; y: card.height - theme.bracket + 1; width: 2; height: theme.bracket }

                ColumnLayout {
                    id: cardCol
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 10

                    RowLayout {
                        spacing: 10
                        Rectangle {
                            implicitWidth: 22; implicitHeight: 22
                            color: "transparent"
                            border.color: card.accent
                            border.width: 1
                            Text {
                                id: glyph
                                anchors.centerIn: parent
                                text: "ク"
                                color: card.accent
                                font.family: theme.cjkFont
                                font.pixelSize: 15
                                font.bold: true
                                transform: Scale { xScale: -1; origin.x: glyph.width / 2 }
                            }
                        }
                        Text {
                            text: "// login · " + root.username
                            color: theme.dim
                            font.family: theme.font
                            font.pixelSize: 10
                            font.letterSpacing: 2
                            font.capitalization: Font.AllUppercase
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "hyprland"
                            color: theme.border
                            font.family: theme.font
                            font.pixelSize: 10
                            font.letterSpacing: 2
                            font.capitalization: Font.AllUppercase
                        }
                    }

                    // password field — always live; the real text is never drawn
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 40
                        color: "transparent"
                        border.color: card.accent === theme.red ? theme.red : passwordInput.activeFocus ? theme.green : theme.border
                        border.width: 1

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: passwordInput.text === "" ? 26 : 12
                            anchors.rightMargin: 40
                            verticalAlignment: Text.AlignVCenter
                            text: root.sessionLaunched ? "entering the matrix…"
                                : passwordInput.text === "" ? "password"
                                : root.showPassword ? passwordInput.text : root.mask
                            color: root.sessionLaunched || passwordInput.text === "" ? theme.dim : theme.green
                            font.family: passwordInput.text !== "" && !root.showPassword ? theme.cjkFont : theme.font
                            font.pixelSize: 15
                            elide: Text.ElideLeft
                        }
                        Rectangle {
                            visible: passwordInput.activeFocus && !root.sessionLaunched
                            width: 9; height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.min(parent.width - 48, 12 + root.mask.length * 15)
                            color: theme.green
                            SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                        }

                        TextInput {
                            id: passwordInput
                            anchors.fill: parent
                            anchors.rightMargin: 36
                            opacity: 0
                            focus: true
                            echoMode: TextInput.Password
                            Component.onCompleted: forceActiveFocus()
                            onTextChanged: {
                                if (text.length < root.mask.length) root.mask = root.mask.slice(0, text.length)
                                while (root.mask.length < text.length)
                                    root.mask += theme.katakana.charAt(Math.floor(Math.random() * theme.katakana.length))
                                if (text.length) root.errorMsg = ""
                            }
                            // Enter: attemptLogin() starts the session if needed, then submits
                            onAccepted: root.attemptLogin()
                            Keys.onReturnPressed: (event) => {
                                if (event.modifiers === Qt.NoModifier) {
                                    event.accepted = true
                                    root.attemptLogin()
                                }
                            }
                            Keys.onEscapePressed: {
                                Greetd.cancelSession()
                                passwordInput.clear()
                            }
                        }

                        // show / hide toggle
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.showPassword ? "ｈｉｄｅ" : "ｓｈｏｗ"
                            color: eyeMouse.containsMouse ? theme.green : theme.dim
                            font.family: theme.font
                            font.pixelSize: 9
                            MouseArea {
                                id: eyeMouse
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.showPassword = !root.showPassword; passwordInput.forceActiveFocus() }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.errorMsg.length > 0 ? "✕ " + root.errorMsg
                            : !root.greetdAvailable ? "⚠ greetd not available (preview)"
                            : "↵ log in · esc clear"
                        color: root.errorMsg.length > 0 || !root.greetdAvailable ? theme.red : theme.dim
                        font.family: theme.font
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

        // ── footer: host · reboot · power off (2nd click confirms) ──
        RowLayout {
            id: footer
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 28
            spacing: 18
            property string armed: ""
            Timer { id: disarm; interval: 3000; onTriggered: footer.armed = "" }

            Text {
                text: (hostFile.text().trim() || "zion").toUpperCase()
                color: theme.dim
                font.family: theme.font
                font.pixelSize: 11
                font.letterSpacing: 2
            }
            Repeater {
                model: [
                    { id: "reboot", label: "REBOOT", cmd: ["systemctl", "reboot"] },
                    { id: "off", label: "POWER OFF", cmd: ["systemctl", "poweroff"] },
                ]
                delegate: Text {
                    id: act
                    required property var modelData
                    text: footer.armed === modelData.id ? "SURE?" : modelData.label
                    color: footer.armed === modelData.id ? theme.red : actMouse.containsMouse ? theme.green : theme.dim
                    font.family: theme.font
                    font.pixelSize: 11
                    font.letterSpacing: 2
                    MouseArea {
                        id: actMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (footer.armed !== act.modelData.id) { footer.armed = act.modelData.id; disarm.restart() }
                            else Quickshell.execDetached(act.modelData.cmd)
                            passwordInput.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }
}
