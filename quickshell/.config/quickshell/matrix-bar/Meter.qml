import QtQuick

// 4px phosphor track; draggable when `interactive`.
Item {
    id: meter
    property real value: 0          // 0..1
    property bool interactive: true
    signal moved(real value)

    implicitHeight: 16
    implicitWidth: 160

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        color: Theme.border

        Rectangle {
            width: Math.max(0, Math.min(1, meter.value)) * parent.width
            height: parent.height
            color: Theme.green
            layer.enabled: true
            layer.effect: Glow { shadowBlur: 0.5 }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: meter.interactive
        cursorShape: Qt.PointingHandCursor
        function set(x) { meter.moved(Math.max(0, Math.min(1, x / width))) }
        onPressed: e => set(e.x)
        onPositionChanged: e => { if (pressed) set(e.x) }
    }
}
