pragma Singleton
import QtQuick
import Quickshell

// Matrix HUD palette — mirrors the "Quickshell bars + widgets" artboard.
Singleton {
    readonly property color bg:        "#020A04"
    readonly property color hudBg:     Qt.rgba(2 / 255, 10 / 255, 4 / 255, 0.76)   // bar
    readonly property color panelBg:   Qt.rgba(2 / 255, 10 / 255, 4 / 255, 0.94)   // widgets/toasts: readable over any window
    readonly property color border:    "#003B00"
    readonly property color green:     "#00FF41"   // primary / active
    readonly property color mid:       "#00B82E"   // body text
    readonly property color dim:       "#008F11"   // labels, idle
    readonly property color light:     "#66FF8C"   // highlights (date)
    readonly property color dark:      "#06260D"   // filled chips
    readonly property color red:       "#FF003C"

    readonly property string font:     "Source Code Pro"
    // katakana/kanji: pin Noto instead of letting Qt pick Droid Sans Fallback
    readonly property string cjkFont:  "Noto Sans CJK JP"
    readonly property int fontSize:    12

    readonly property int barMargin:   12
    readonly property int barHeight:   36
    readonly property int bracket:     14     // HUD corner bracket arm length
    // top margin for popovers/toasts sitting under the floating bar
    readonly property int belowBar:    barMargin + barHeight + 8
}
