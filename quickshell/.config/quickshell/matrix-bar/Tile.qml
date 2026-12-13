import QtQuick
import QtQuick.Layouts

// Quick-settings toggle tile (design: icon · bold title · status line).
Rectangle {
    id: tile
    property string icon: ""
    property string title: ""
    property string status: ""
    property bool on: false
    signal clicked()

    Layout.fillWidth: true
    implicitHeight: 54
    color: on ? Qt.rgba(0, 1, 0.25, 0.14) : mouse.containsMouse ? Theme.dark : "transparent"
    border.color: on ? Theme.green : Theme.border
    border.width: 1

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10
        Icon { name: tile.icon; color: tile.on ? Theme.green : Theme.mid }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            HudText { text: tile.title; color: tile.on ? Theme.green : Theme.mid; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
            HudText { text: tile.status; color: tile.on ? Theme.mid : Theme.dim; font.pixelSize: 11; Layout.fillWidth: true; elide: Text.ElideRight }
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tile.clicked() }
}
