import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower

// One screen of the lock: code rain, big clock, auth card. Typing goes
// straight into the password (no click needed); Enter submits; Esc clears.
Rectangle {
    id: surface
    required property LockContext ctx
    property bool primary: true            // only the primary screen types the wake-up line
    property bool debug: false             // log focus + key *arrival* (never key values)
    color: "#000000"

    SystemClock { id: clock; precision: SystemClock.Seconds }
    Timer {
        running: surface.debug; interval: 2000; repeat: true
        onTriggered: console.warn("TEST: tick — input.activeFocus =", input.activeFocus, "window.active =", input.Window.active, "activeFocusItem =", input.Window.activeFocusItem)
    }

    component Glow: MultiEffect {
        property color tint: Theme.green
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
                    color: Theme.green
                    font.family: Theme.font
                    font.pixelSize: 132
                    font.bold: true
                    font.letterSpacing: -4
                    layer.enabled: true
                    layer.effect: Glow {}
                }
                Text {
                    text: ":" + Qt.formatTime(clock.date, "ss")
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 44
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 22
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDate(clock.date, "dddd // dd.MM.yyyy").toUpperCase()
                color: Theme.light
                font.family: Theme.font
                font.pixelSize: 16
                font.bold: true
                font.letterSpacing: 3
            }
        }

        // ── wake-up line, typed out ──
        Text {
            id: wake
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            readonly property string full: "wake up, " + (Quickshell.env("USER") ?? "neo") + "…"
            property int shown: surface.primary ? 0 : full.length
            text: full.slice(0, shown) + (cursorOn ? "▌" : " ")
            property bool cursorOn: true
            color: Theme.mid
            font.family: Theme.font
            font.pixelSize: 15
            Timer { interval: 85; running: wake.shown < wake.full.length; repeat: true; onTriggered: wake.shown++ }
            Timer { interval: 530; running: true; repeat: true; onTriggered: wake.cursorOn = !wake.cursorOn }
        }

        // ── auth card ──
        Rectangle {
            id: card
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            implicitWidth: 440
            implicitHeight: cardCol.implicitHeight + 36
            color: Theme.panelBg
            border.color: Theme.border
            border.width: 1
            readonly property color accent: surface.ctx.failed ? Theme.red : Theme.green

            transform: Translate { id: shake }
            SequentialAnimation {
                id: shakeAnim
                loops: 2
                NumberAnimation { target: shake; property: "x"; to: -10; duration: 40 }
                NumberAnimation { target: shake; property: "x"; to: 10; duration: 80 }
                NumberAnimation { target: shake; property: "x"; to: 0; duration: 40 }
            }
            Connections {
                target: surface.ctx
                function onFailuresChanged() { shakeAnim.start() }
            }

            component Arm: Rectangle { color: card.accent; z: 10 }
            Arm { x: -1; y: -1; width: Theme.bracket; height: 2 }
            Arm { x: -1; y: -1; width: 2; height: Theme.bracket }
            Arm { x: card.width - Theme.bracket + 1; y: -1; width: Theme.bracket; height: 2 }
            Arm { x: card.width - 1; y: -1; width: 2; height: Theme.bracket }
            Arm { x: -1; y: card.height - 1; width: Theme.bracket; height: 2 }
            Arm { x: -1; y: card.height - Theme.bracket + 1; width: 2; height: Theme.bracket }
            Arm { x: card.width - Theme.bracket + 1; y: card.height - 1; width: Theme.bracket; height: 2 }
            Arm { x: card.width - 1; y: card.height - Theme.bracket + 1; width: 2; height: Theme.bracket }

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
                            font.family: Theme.cjkFont
                            font.pixelSize: 15
                            font.bold: true
                            transform: Scale { xScale: -1; origin.x: glyph.width / 2 }
                        }
                    }
                    Text {
                        text: "// locked · " + (Quickshell.env("USER") ?? "")
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.letterSpacing: 2
                        font.capitalization: Font.AllUppercase
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    color: "transparent"
                    border.color: card.accent === Theme.red ? Theme.red : input.activeFocus ? Theme.green : Theme.border
                    border.width: 1

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: surface.ctx.password === "" ? 26 : 12
                        anchors.rightMargin: 12
                        verticalAlignment: Text.AlignVCenter
                        text: surface.ctx.busy ? "authenticating…"
                            : surface.ctx.password === "" ? "password" : surface.ctx.mask
                        color: surface.ctx.busy || surface.ctx.password === "" ? Theme.dim : Theme.green
                        font.family: surface.ctx.password !== "" && !surface.ctx.busy ? Theme.cjkFont : Theme.font
                        font.pixelSize: 15
                        elide: Text.ElideLeft
                    }
                    Rectangle {
                        visible: input.activeFocus && !surface.ctx.busy
                        width: 9; height: 18
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.min(parent.width - 20, 12 + surface.ctx.mask.length * 15)
                        color: Theme.green
                        SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                    }
                    TextInput {
                        id: input
                        anchors.fill: parent
                        opacity: 0                      // the real password is never drawn
                        echoMode: TextInput.Password
                        enabled: !surface.ctx.busy
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        onTextChanged: surface.ctx.setPassword(text)
                        onAccepted: surface.ctx.submit()
                        Keys.onEscapePressed: text = ""
                        onActiveFocusChanged: if (surface.debug) console.warn("TEST: input activeFocus =", activeFocus, "window.active =", input.Window.active)
                        Keys.onPressed: event => { if (surface.debug) console.warn("TEST: key event reached input (len now", text.length + ")") ; event.accepted = false }
                        Connections {
                            target: surface.ctx
                            function onPasswordChanged() { if (surface.ctx.password !== input.text) input.text = surface.ctx.password }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: surface.ctx.message !== "" ? "✕ " + surface.ctx.message : "↵ unlock · esc clear"
                    color: surface.ctx.message !== "" ? Theme.red : Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }
        }
    }

    // ── footer: battery + host ──
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 28
        spacing: 18
        Text {
            visible: UPower.displayDevice?.isLaptopBattery ?? false
            text: "BAT " + Math.round((UPower.displayDevice?.percentage ?? 0) * 100) + "%"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 11
            font.letterSpacing: 2
        }
        Text {
            text: "SYSTEM LOCKED"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 11
            font.letterSpacing: 2
        }
    }
}
