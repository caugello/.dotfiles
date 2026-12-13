import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit

// Polkit authentication agent: themed full-screen prompt when an app asks
// for admin rights. Password is echoed as katakana noise, never shown.
Scope {
    id: scope

    PolkitAgent { id: agent }
    readonly property var flow: agent.flow
    readonly property bool active: agent.isActive && flow !== null

    PanelWindow {
        id: win
        visible: scope.active
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "matrix-polkit"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: Qt.rgba(0, 0.02, 0.01, 0.72)

        onVisibleChanged: if (visible) { input.text = ""; input.forceActiveFocus() }

        HudFrame {
            id: card
            anchors.centerIn: parent
            width: 460
            height: col.implicitHeight + 40
            color: Theme.panelBg
            accent: scope.flow?.failed ? Theme.red : Theme.green

            // shake on wrong password
            transform: Translate { id: shake }
            SequentialAnimation {
                id: shakeAnim
                loops: 2
                NumberAnimation { target: shake; property: "x"; to: -8; duration: 40 }
                NumberAnimation { target: shake; property: "x"; to: 8; duration: 80 }
                NumberAnimation { target: shake; property: "x"; to: 0; duration: 40 }
            }
            Connections {
                target: scope.flow
                function onFailedChanged() { if (scope.flow.failed) { shakeAnim.start(); input.text = "" } }
            }

            ColumnLayout {
                id: col
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                RowLayout {
                    spacing: 12
                    Icon { name: "lock"; size: 28; color: card.accent }
                    ColumnLayout {
                        spacing: 0
                        Caption { text: "// authentication required" }
                        HudText {
                            text: scope.flow?.actionId ?? ""
                            color: Theme.dim
                            font.pixelSize: 10
                            Layout.maximumWidth: 360
                            elide: Text.ElideMiddle
                        }
                    }
                }

                HudText {
                    text: scope.flow?.message ?? ""
                    color: Theme.light
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }

                HudText { text: "password for " + Quickshell.env("USER"); color: Theme.dim }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    color: "transparent"
                    border.color: scope.flow?.failed ? Theme.red : input.activeFocus ? Theme.green : Theme.border
                    border.width: 1

                    // what you see: katakana noise, one glyph per typed char
                    HudText {
                        anchors.fill: parent
                        anchors.leftMargin: input.text.length === 0 ? 24 : 10
                        anchors.rightMargin: 10
                        text: input.text.length === 0
                              ? (scope.flow?.inputPrompt || "password").replace(/:\s*$/, "").toLowerCase()
                              : (scope.flow?.responseVisible ? input.text : input.mask)
                        color: input.text.length === 0 ? Theme.dim : Theme.green
                        font.family: input.text.length > 0 && !scope.flow?.responseVisible ? Theme.cjkFont : Theme.font
                        elide: Text.ElideLeft
                    }
                    Rectangle {
                        visible: input.activeFocus
                        width: 8; height: 16
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.min(parent.width - 18, 10 + input.mask.length * 13)
                        color: Theme.green
                        // only while focused (see ClipboardPanel: looping animations keep the bar redrawing)
                        SequentialAnimation on opacity { running: input.activeFocus; loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                    }
                    TextInput {
                        id: input
                        anchors.fill: parent
                        opacity: 0                        // real text never rendered
                        echoMode: TextInput.Password
                        focus: true
                        property string mask: ""
                        readonly property string pool: "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ"
                        onTextChanged: {
                            if (text.length < mask.length) mask = mask.slice(0, text.length)
                            while (mask.length < text.length) mask += pool.charAt(Math.floor(Math.random() * pool.length))
                        }
                        onAccepted: if (scope.flow?.isResponseRequired) scope.flow.submit(text)
                        Keys.onEscapePressed: scope.flow?.cancelAuthenticationRequest()
                    }
                }

                HudText {
                    visible: text !== ""
                    text: scope.flow?.failed ? "✕ access denied — try again" : (scope.flow?.supplementaryMessage ?? "")
                    color: scope.flow?.failed || scope.flow?.supplementaryIsError ? Theme.red : Theme.dim
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    HudButton { label: "Cancel"; onClicked: scope.flow?.cancelAuthenticationRequest() }
                    HudButton {
                        label: "Authenticate"
                        active: input.text !== ""
                        available: scope.flow?.isResponseRequired ?? false
                        onClicked: scope.flow.submit(input.text)
                    }
                }
            }
        }
    }
}
