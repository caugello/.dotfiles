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
    // image (image-path / image-data hint): screenshot previews, avatars
    Image {
        readonly property string src: nb.notification?.image ?? ""
        // Quickshell routes image-path hints through the icon provider
        // ("image://icon//abs/path.png"), which can't load files → load them directly
        readonly property string url: {
            const m = src.match(/^image:\/\/icon\/(\/.+)$/)
            return m ? "file://" + m[1] : src.startsWith("/") ? "file://" + src : src
        }
        visible: src !== "" && status === Image.Ready
        source: url
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.preferredHeight: visible ? Math.min(150, implicitHeight * width / Math.max(1, implicitWidth)) : 0
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignLeft
        asynchronous: true
        sourceSize.width: 640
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
