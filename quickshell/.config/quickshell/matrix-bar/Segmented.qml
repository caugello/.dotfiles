import QtQuick
import QtQuick.Layouts

// Segmented picker: options = [{ label, active, onPick }]
Rectangle {
    id: seg
    property var options: []
    Layout.fillWidth: true
    implicitHeight: 30
    color: "transparent"
    border.color: Theme.border
    border.width: 1
    RowLayout {
        anchors.fill: parent
        anchors.margins: 1
        spacing: 0
        Repeater {
            model: seg.options
            delegate: Rectangle {
                id: opt
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: modelData.active ? Theme.green : optMouse.containsMouse ? Theme.dark : "transparent"
                HudText {
                    anchors.centerIn: parent
                    text: opt.modelData.label
                    color: opt.modelData.active ? Theme.bg : Theme.mid
                    font.bold: opt.modelData.active
                }
                MouseArea {
                    id: optMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: opt.modelData.onPick()
                }
            }
        }
    }
}
