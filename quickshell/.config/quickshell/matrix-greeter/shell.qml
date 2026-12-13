// ═══════════════════════════════════════════════════════════════════════════
//  MATRIX GREETER — quickshell greeter for greetd (run under cage)
//  greetd config: command = "cage -d -- quickshell --config matrix-greeter"
//  NOTE: cage does NOT support wlr-layer-shell — must use a plain Window,
//  not PanelWindow/WlrLayershell (that was why the greeter died on boot).
//  Matrix aesthetic: black bg, phosphor green, hard corners, mono font.
// ═══════════════════════════════════════════════════════════════════════════

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    // ── theme (matches matrix-bar) ─────────────────────────────────────────
    QtObject {
        id: theme
        readonly property color bg:       "#020A04"
        readonly property color bgCard:   "#022D0D"
        readonly property color green:    "#00FF41"
        readonly property color greenDim: "#024D15"
        readonly property color text:     "#00FF41"
        readonly property color textDim:  "#0A8F33"
        readonly property color red:      "#FF3B30"
        readonly property int   fontSize: 14
        readonly property string font:    "Source Code Pro"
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
    }

    // PAM messages arrive via authMessage; failures via authFailure
    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) {
                root.errorMsg = message
            }
            if (responseRequired) {
                // greetd is asking for input right now — make sure we get keys
                passwordInput.forceActiveFocus()
            }
        }
        function onAuthFailure(message) {
            root.errorMsg = message || "Authentication failed"
            passwordInput.clear()
            passwordInput.forceActiveFocus()
        }
        function onStateChanged() {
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
        if (Greetd.state !== GreetdState.Authenticating) {
            // session not up yet — poll briefly until greetd asks for it
            submitRetry.restart()
            return
        }
        submitRetry.stop()
        submitRetry.tries = 0
        if (passwordInput.text.length === 0) return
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
            if (Greetd.state === GreetdState.Authenticating) {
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

    // ── window (plain XDG toplevel — cage has no layer-shell) ─────────────
    FloatingWindow {
        id: greeterWindow
        title: "Matrix Greeter"
        implicitWidth: 420
        implicitHeight: 640
        color: theme.bg
        maximized: true
        visible: true

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 24
            width: 360

            // ── logo / title ──
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "░░░ ARCADE ░░░"
                color: theme.textDim
                font.pixelSize: 11
                font.family: theme.font
                font.letterSpacing: 4
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "⏻"
                color: theme.green
                font.pixelSize: 48
            }

            // ── clock ──
            Text {
                id: clock
                Layout.alignment: Qt.AlignHCenter
                color: theme.text
                font.pixelSize: 40
                font.family: theme.font
                font.bold: true
                text: Qt.formatTime(new Date(), "hh:mm")

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clock.text = Qt.formatTime(new Date(), "hh:mm")
                }
            }

            Text {
                id: dateText
                Layout.alignment: Qt.AlignHCenter
                color: theme.textDim
                font.pixelSize: 12
                font.family: theme.font
                text: Qt.formatDate(new Date(), "dddd, MMMM d")

                Timer {
                    interval: 60000
                    running: true
                    repeat: true
                    onTriggered: dateText.text = Qt.formatDate(new Date(), "dddd, MMMM d")
                }
            }

            Item { Layout.preferredHeight: 20 }

            // ── login card ──
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 360
                Layout.preferredHeight: loginCol.implicitHeight + 32
                color: theme.bgCard
                radius: 0

                ColumnLayout {
                    id: loginCol
                    anchors.centerIn: parent
                    width: parent.width - 40
                    spacing: 12

                    // username (shown when not yet authenticating)
                    Text {
                        visible: !authenticating
                        text: username
                        color: theme.text
                        font.pixelSize: 16
                        font.family: theme.font
                        font.bold: true
                        Layout.alignment: Qt.AlignHCenter
                    }

                    // password field
                    Rectangle {
                        visible: authenticating
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        color: "transparent"
                        border.color: passwordInput.activeFocus ? theme.green : theme.greenDim
                        border.width: 1
                        radius: 0

                        TextInput {
                            id: passwordInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            color: theme.text
                            font.pixelSize: theme.fontSize
                            font.family: theme.font
                            echoMode: showPassword ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "●"
                            onAccepted: root.submit()
                            // Belt and suspenders: TextInput.acceptedInterval defaults
                            // to 0, so pressing Enter fires onAccepted immediately.
                            // Keys.onReturnPressed covers any case where the field
                            // lacks active focus but still has keys.
                            Keys.onReturnPressed: (event) => {
                                if (event.modifiers === Qt.NoModifier) {
                                    event.accepted = true
                                    root.submit()
                                }
                            }
                            Keys.onEscapePressed: {
                                Greetd.cancelSession()
                                passwordInput.clear()
                                focus = false
                            }
                        }

                        // toggle visibility
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: showPassword ? "👁" : "🕶"
                            color: theme.textDim
                            font.pixelSize: 12
                            MouseArea {
                                anchors.fill: parent
                                onClicked: showPassword = !showPassword
                            }
                        }
                    }

                    // error message
                    Text {
                        visible: errorMsg.length > 0
                        text: errorMsg
                        color: theme.red
                        font.pixelSize: 11
                        font.family: theme.font
                        Layout.alignment: Qt.AlignHCenter
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                    }

                    // login button
                    Rectangle {
                        visible: !authenticating
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 200
                        Layout.preferredHeight: 36
                        color: loginMouse.pressed ? theme.green : "transparent"
                        border.color: theme.green
                        border.width: 1
                        radius: 0

                        Text {
                            anchors.centerIn: parent
                            text: "LOGIN"
                            color: loginMouse.pressed ? theme.bg : theme.green
                            font.pixelSize: 13
                            font.family: theme.font
                            font.bold: true
                            font.letterSpacing: 3
                        }

                        MouseArea {
                            id: loginMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: attemptLogin()
                        }
                    }

                    // hint when authenticating
                    Text {
                        visible: authenticating
                        text: "press ENTER to login · ESC to cancel"
                        color: theme.textDim
                        font.pixelSize: 10
                        font.family: theme.font
                        Layout.alignment: Qt.AlignHCenter
                        opacity: 0.7
                    }
                }
            }

            Item { Layout.preferredHeight: 10 }

            // ── footer ──
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: greetdAvailable ? "" : "⚠ greetd not available"
                color: theme.red
                font.pixelSize: 10
                font.family: theme.font
                visible: !greetdAvailable
            }
        }

        // scanline overlay (CRT effect)
        Repeater {
            model: parent.height / 4
            delegate: Rectangle {
                width: parent.width
                height: 1
                y: index * 4
                color: "#000000"
                opacity: 0.15
            }
        }
    }
}