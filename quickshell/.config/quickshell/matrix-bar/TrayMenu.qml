import QtQuick
import QtQuick.Layouts
import Quickshell

// Themed replacement for a tray app's native context menu (DBusMenu),
// with drill-down submenus.
Popover {
    id: panel
    panel: "tray"
    cardWidth: 280

    property var stack: []                       // submenu handles, deepest last
    readonly property var current: stack.length ? stack[stack.length - 1] : (Ui.trayItem?.menu ?? null)
    onShownChanged: stack = []

    QsMenuOpener { id: opener; menu: panel.current }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Icon {
            visible: panel.stack.length > 0
            name: "left"; size: 14; color: Theme.mid
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: panel.stack = panel.stack.slice(0, -1) }
        }
        Caption {
            text: "// " + (Ui.trayItem?.title || Ui.trayItem?.tooltipTitle || Ui.trayItem?.id || "tray")
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }

    Repeater {
        model: opener.children
        delegate: Item {
            id: entry
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: modelData.isSeparator ? 9 : row.implicitHeight

            Rectangle {
                visible: entry.modelData.isSeparator
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Theme.border
            }

            HudRow {
                id: row
                visible: !entry.modelData.isSeparator
                width: parent.width
                clickable: entry.modelData.enabled
                onClicked: {
                    if (entry.modelData.hasChildren) panel.stack = panel.stack.concat([entry.modelData])
                    else { entry.modelData.triggered(); Ui.openPanel = "" }
                }
                Icon {
                    visible: entry.modelData.buttonType !== QsMenuButtonType.None
                    name: entry.modelData.checkState === Qt.Checked ? "check" : ""
                    size: 12
                    Layout.preferredWidth: 12
                }
                HudText {
                    text: entry.modelData.text.replace(/_(?=\S)/g, "")      // strip mnemonic underscores
                    color: entry.modelData.enabled ? Theme.mid : Theme.border
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Icon { visible: entry.modelData.hasChildren; name: "right"; size: 12; color: Theme.dim }
            }
        }
    }
}
