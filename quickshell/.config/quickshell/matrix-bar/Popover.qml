import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// HUD widget card dropped under the bar item that opened it.
// Closes on outside click or Escape.
PanelWindow {
    id: pop
    required property string panel
    property int cardWidth: 320
    property bool grabKeys: false       // opened from a keybind and typed into → take the keyboard
    default property alias content: col.data
    readonly property bool shown: Ui.openPanel === panel

    visible: shown
    screen: Ui.screen ?? Quickshell.screens[0]

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "matrix-bar-popover"
    WlrLayershell.keyboardFocus: !shown ? WlrKeyboardFocus.None
                               : grabKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins {
        top: Theme.belowBar
        left: {
            const sw = pop.screen?.width ?? 1920
            const want = Ui.anchorX < 0 ? sw : Ui.anchorX - cardWidth / 2
            return Math.round(Math.max(Theme.barMargin, Math.min(sw - cardWidth - Theme.barMargin, want)))
        }
    }
    implicitWidth: cardWidth
    implicitHeight: col.implicitHeight + 32
    color: "transparent"

    HudFrame { anchors.fill: parent; color: Theme.panelBg }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ui.openPanel = ""
    }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12
    }

    HyprlandFocusGrab {
        windows: [pop]
        active: pop.visible
        onCleared: if (Ui.openPanel === pop.panel) Ui.close()
    }
}
