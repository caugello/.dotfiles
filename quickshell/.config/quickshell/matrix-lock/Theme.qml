pragma Singleton
import QtQuick
import Quickshell

// mirrors matrix-bar/Theme.qml
Singleton {
    readonly property color bg:      "#020A04"
    readonly property color panelBg: Qt.rgba(2 / 255, 10 / 255, 4 / 255, 0.90)
    readonly property color border:  "#003B00"
    readonly property color green:   "#00FF41"
    readonly property color mid:     "#00B82E"
    readonly property color dim:     "#008F11"
    readonly property color light:   "#66FF8C"
    readonly property color dark:    "#06260D"
    readonly property color red:     "#FF003C"
    readonly property string font:   "Source Code Pro"
    readonly property string cjkFont: "Noto Sans CJK JP"
    readonly property int bracket:   14
    readonly property string katakana: "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ"
}
