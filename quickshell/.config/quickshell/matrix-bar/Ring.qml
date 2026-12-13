import QtQuick
import QtQuick.Shapes

// Circular gauge (design "// system" rings).
Item {
    id: ring
    property real value: 0       // 0..1
    property string label: ""
    property string text: Math.round(value * 100) + "%"
    property color tint: Theme.green
    property real size: 92

    implicitWidth: size
    implicitHeight: size

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.border; strokeWidth: 6; fillColor: "transparent"
            PathAngleArc { centerX: ring.size / 2; centerY: ring.size / 2; radiusX: ring.size / 2 - 5; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: ring.tint; strokeWidth: 6; fillColor: "transparent"; capStyle: ShapePath.FlatCap
            PathAngleArc {
                centerX: ring.size / 2; centerY: ring.size / 2; radiusX: ring.size / 2 - 5; radiusY: radiusX
                startAngle: -90; sweepAngle: 360 * Math.max(0, Math.min(1, ring.value))
                Behavior on sweepAngle { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
    }
    Column {
        anchors.centerIn: parent
        HudText { anchors.horizontalCenter: parent.horizontalCenter; text: ring.text; color: ring.tint; font.bold: true; font.pixelSize: 15 }
        HudText { anchors.horizontalCenter: parent.horizontalCenter; text: ring.label; color: Theme.dim; font.pixelSize: 10; font.letterSpacing: 1 }
    }
}
