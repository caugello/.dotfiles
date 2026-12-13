import QtQuick
import QtQuick.Layouts

// Clickable cluster in the bar (icon + label). Content is vertically centered.
// Left click = open widget; right / middle click = quick action; wheel = adjust.
Item {
    id: item
    default property alias content: row.data
    property alias spacing: row.spacing
    property bool clickable: true
    readonly property bool hovered: mouse.containsMouse
    // screen-x of this item's centre, for anchoring its popover
    function centerX() { return mapToItem(null, width / 2, 0).x + Theme.barMargin }

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(var event)

    implicitWidth: row.implicitWidth
    implicitHeight: Theme.barHeight

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        height: 1
        color: Theme.green
        opacity: item.hovered && item.clickable ? 0.6 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: item.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: event => {
            if (event.button === Qt.RightButton) item.rightClicked()
            else if (event.button === Qt.MiddleButton) item.middleClicked()
            else item.clicked()
        }
        onWheel: event => item.scrolled(event)
    }
}
