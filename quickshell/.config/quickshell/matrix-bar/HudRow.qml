import QtQuick
import QtQuick.Layouts

// Selectable list row with hover highlight; `active` marks the current choice.
Rectangle {
    id: r
    default property alias content: row.data
    property bool active: false
    property bool clickable: true
    signal clicked()

    Layout.fillWidth: true
    implicitHeight: Math.max(30, row.implicitHeight + 10)
    color: active ? Qt.rgba(0, 1, 0.25, 0.10) : mouse.containsMouse && clickable ? Theme.dark : "transparent"
    border.color: active ? Theme.green : "transparent"
    border.width: 1

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: r.clickable
        cursorShape: Qt.PointingHandCursor
        onClicked: r.clicked()
    }

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 8
    }
}
