import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications

// Incoming notifications, stacked top-right under the bar on the focused screen.
PanelWindow {
    id: toasts
    visible: Notifs.toasts.length > 0 && Ui.openPanel === ""     // step aside while any widget is open
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "matrix-bar-toast"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins { top: Theme.belowBar; right: Theme.barMargin }
    implicitWidth: 340
    implicitHeight: Math.max(1, stack.implicitHeight)
    color: "transparent"

    ColumnLayout {
        id: stack
        width: parent.width
        spacing: 8

        Repeater {
            model: Notifs.toasts
            delegate: HudFrame {
                id: toast
                required property var modelData
                readonly property bool critical: modelData.urgency === NotificationUrgency.Critical

                Layout.fillWidth: true
                implicitHeight: body.implicitHeight + 24
                accent: critical ? Theme.red : Theme.green
                color: Theme.panelBg

                Timer {
                    running: !toast.critical && !hover.containsMouse
                    interval: toast.modelData.expireTimeout > 0 ? toast.modelData.expireTimeout * 1000 : 6000
                    onTriggered: Notifs.dropToast(toast.modelData)
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const def = toast.modelData.actions.find(a => a.identifier === "default")
                        if (def) def.invoke()
                        else Notifs.dropToast(toast.modelData)
                    }
                }

                NotifBody {
                    id: body
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    notification: toast.modelData
                }
            }
        }
    }
}
