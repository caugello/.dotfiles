import QtQuick
import QtQuick.Layouts

// app · age · ×  /  summary  /  body — shared by toasts and the popover list.
ColumnLayout {
    id: nb
    required property var notification
    spacing: 2

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        HudText {
            text: nb.notification?.appName || "System"
            color: Theme.green
            font.bold: true
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        HudText { text: Notifs.ago(nb.notification); color: Theme.dim }
        Icon {
            name: "x"
            size: 12
            color: xMouse.containsMouse ? Theme.green : Theme.dim
            MouseArea {
                id: xMouse
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: nb.notification.dismiss()
            }
        }
    }
    HudText {
        visible: text !== ""
        text: nb.notification?.summary ?? ""
        color: Theme.light
        Layout.fillWidth: true
        elide: Text.ElideRight
    }
    HudText {
        visible: text !== ""
        text: nb.notification?.body ?? ""
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
    }
    // non-default actions as buttons (default = click the card)
    RowLayout {
        readonly property var extra: (nb.notification?.actions ?? []).filter(a => a.identifier !== "default")
        visible: extra.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 6
        Repeater {
            model: parent.extra
            delegate: HudButton {
                required property var modelData
                implicitHeight: 26
                label: modelData.text
                onClicked: modelData.invoke()
            }
        }
    }
}
