import QtQuick
import QtQuick.Layouts

// Bordered action button: icon and/or label. `active` fills it, `danger` turns it red.
Rectangle {
    id: btn
    property string icon: ""
    property string label: ""
    property bool active: false
    property bool danger: false
    property bool available: true
    property string tip: ""
    signal clicked()

    readonly property color tint: !available ? Theme.border : danger ? Theme.red : active ? Theme.bg : Theme.green

    Layout.fillWidth: true
    implicitHeight: 30
    implicitWidth: Math.max(30, row.implicitWidth + 16)
    color: active ? Theme.green
         : mouse.containsMouse && available ? (danger ? Qt.rgba(1, 0, 0.24, 0.15) : Theme.dark)
         : "transparent"
    border.color: danger ? Theme.red : active ? Theme.green : Theme.border
    border.width: 1

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Icon { visible: btn.icon !== ""; name: btn.icon; size: 14; color: btn.tint; anchors.verticalCenter: parent.verticalCenter }
        HudText { visible: btn.label !== ""; text: btn.label; color: btn.tint; font.bold: btn.active; anchors.verticalCenter: parent.verticalCenter }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.available
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
