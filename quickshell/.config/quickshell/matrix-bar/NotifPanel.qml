import QtQuick
import QtQuick.Layouts
import Quickshell

// Notifications widget: do-not-disturb, clear all, list with inline actions
// (click a card = its default action).
//   bar: click = open · right-click = toggle DND
Popover {
    id: panel
    panel: "notifs"
    cardWidth: 380
    onShownChanged: if (shown) Notifs.unread = false

    RowLayout {
        Layout.fillWidth: true
        Caption { text: "// notifications"; Layout.fillWidth: true }
        HudText {
            visible: Notifs.list.length > 0
            text: "clear"
            color: clearMouse.containsMouse ? Theme.green : Theme.dim
            MouseArea { id: clearMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.clearAll() }
        }
    }

    Tile {
        icon: Notifs.dnd ? "dnd" : "bell"
        title: "Do not disturb"
        status: Notifs.dnd ? "Toasts silenced · still collected here" : "Off"
        on: Notifs.dnd
        onClicked: Notifs.dnd = !Notifs.dnd
    }

    HudText { visible: Notifs.list.length === 0; text: "no notifications"; color: Theme.dim }

    Repeater {
        model: Notifs.list.slice().reverse().slice(0, 6)
        delegate: Rectangle {
            id: card
            required property var modelData
            readonly property var extra: modelData.actions.filter(a => a.identifier !== "default")
            Layout.fillWidth: true
            implicitHeight: inner.implicitHeight + 18
            color: cardMouse.containsMouse ? Theme.dark : "transparent"
            border.color: Theme.border
            border.width: 1
            MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const def = card.modelData.actions.find(a => a.identifier === "default")
                    if (def) { def.invoke(); Ui.openPanel = "" }
                }
            }
            ColumnLayout {
                id: inner
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12; topMargin: 9 }
                spacing: 8
                NotifBody { Layout.fillWidth: true; notification: card.modelData }
                RowLayout {
                    visible: card.extra.length > 0
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: card.extra
                        delegate: HudButton {
                            required property var modelData
                            implicitHeight: 26
                            label: modelData.text
                            onClicked: modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
