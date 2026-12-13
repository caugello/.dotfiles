import QtQuick
import QtQuick.Shapes

// Stroke icon drawn from a 24x24 SVG path (same set as the design mockup).
Item {
    id: icon
    property string name
    property color color: Theme.green
    property real size: 16

    implicitWidth: size
    implicitHeight: size

    readonly property var paths: ({
        cpu:   "M5 5h14v14H5zM9 9h6v6H9zM9 1v4M15 1v4M9 19v4M15 19v4M1 9h4M1 15h4M19 9h4M19 15h4",
        vol:   "M3 9v6h4l5 4V5L7 9zM16 8a5 5 0 0 1 0 8",
        mute:  "M3 9v6h4l5 4V5L7 9zM16 9l5 6M21 9l-5 6",
        bt:    "M6 7l12 10-6 5V2l6 5L6 17",
        wifi:  "M2 9a15 15 0 0 1 20 0M5 13a10 10 0 0 1 14 0M8.5 16.5a5 5 0 0 1 7 0M11 20a1 1 0 1 0 2 0a1 1 0 1 0 -2 0",
        eth:   "M4 14h16v6H4zM8 14v-4h8v4M12 10V4M8 20v-3M12 20v-3M16 20v-3",
        bat:   "M2 7h18v10H2zM22 11v2M5 10v4M8 10v4M11 10v4M14 10v4",
        bolt:  "M2 7h18v10H2zM22 11v2M12 8l-3 4h4l-3 4",
        bell:  "M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21h4",
        pwr:   "M12 2v10M6 6a8 8 0 1 0 12 0",
        lock:  "M5 11h14v10H5zM8 11V7a4 4 0 0 1 8 0v4",
        note:  "M9 18V5l12-2v13M9 18a3 3 0 1 1-6 0a3 3 0 0 1 6 0M21 16a3 3 0 1 1-6 0a3 3 0 0 1 6 0",
        x:     "M6 6l12 12M18 6L6 18",
        mic:   "M12 2a3 3 0 0 1 3 3v6a3 3 0 0 1-6 0V5a3 3 0 0 1 3-3zM5 11a7 7 0 0 0 14 0M12 18v4",
        micoff:"M12 2a3 3 0 0 1 3 3v6a3 3 0 0 1-6 0V5a3 3 0 0 1 3-3zM5 11a7 7 0 0 0 14 0M12 18v4M3 3l18 18",
        moon:  "M20 14a8 8 0 1 1-10-10 6 6 0 0 0 10 10z",
        sun:   "M8 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5L19 19M5 19l1.5-1.5M17.5 6.5L19 5",
        cloud: "M7 18a4 4 0 0 1-.5-8A6 6 0 0 1 18 9.5 4.3 4.3 0 0 1 17.5 18z",
        csun:  "M8 3v1M3 8h1M4.5 4.5l.7.7M11.5 4.5l-.7.7M5.5 10a3 3 0 1 1 5.2-2.2M9 20a3.5 3.5 0 0 1-.4-7A5 5 0 0 1 18 12.6 3.7 3.7 0 0 1 17.5 20z",
        rain:  "M7 15a4 4 0 0 1-.5-8A6 6 0 0 1 18 6.5 4.3 4.3 0 0 1 17.5 15zM8 21l1-2M12 21l1-2M16 21l1-2",
        snow:  "M7 15a4 4 0 0 1-.5-8A6 6 0 0 1 18 6.5 4.3 4.3 0 0 1 17.5 15zM8 19h.01M12 21h.01M16 19h.01M10 22h.01M14 18h.01",
        storm: "M7 15a4 4 0 0 1-.5-8A6 6 0 0 1 18 6.5 4.3 4.3 0 0 1 17.5 15zM13 13l-3 4h4l-3 4",
        fog:   "M7 12a4 4 0 0 1-.5-8A6 6 0 0 1 18 3.5M3 16h18M5 20h14",
        coffee:"M4 8h13v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5zM17 10h1a3 3 0 0 1 0 6h-1M8 2v3M12 2v3",
        refresh:"M20 11a8 8 0 1 0-2.3 5.7M20 4v7h-7",
        gear:  "M9 12a3 3 0 1 0 6 0a3 3 0 1 0 -6 0M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1",
        copy:  "M8 8h12v12H8zM4 16V4h12",
        plus:  "M12 5v14M5 12h14",
        left:  "M15 6l-6 6 6 6",
        right: "M9 6l6 6-6 6",
        shuffle:"M3 7h4l10 10h4M3 17h4l3-3M14 10l3-3h4M18 4l3 3-3 3M18 14l3 3-3 3",
        repeat:"M4 11V9a3 3 0 0 1 3-3h13M17 3l3 3-3 3M20 13v2a3 3 0 0 1-3 3H4M7 21l-3-3 3-3",
        check: "M5 12l5 5 9-10",
        full:  "M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5",
        float: "M8 8h12v12H8zM4 16V4h12",
        center:"M4 4h16v16H4zM9 12h6M12 9v6",
        kill:  "M12 2a7 7 0 0 0-4 12.7V18h8v-3.3A7 7 0 0 0 12 2zM9 22h6M9.5 10h.01M14.5 10h.01",
        term:  "M3 4h18v16H3zM7 9l3 3-3 3M13 15h4",
        up:    "M12 19V5M6 11l6-6 6 6",
        down:  "M12 5v14M6 13l6 6 6-6",
        link:  "M10 14a5 5 0 0 0 7 0l3-3a5 5 0 0 0-7-7l-1 1M14 10a5 5 0 0 0-7 0l-3 3a5 5 0 0 0 7 7l1-1",
        dnd:   "M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21h4M3 3l18 18",
        scan:  "M4 8V4h4M20 8V4h-4M4 16v4h4M20 16v4h-4M8 12h8",
        cam:   "M3 7h12v10H3zM15 10l6-3v10l-6-3",
        screen:"M3 4h18v12H3zM8 20h8M12 16v4",
        trash: "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13",
        folder:"M3 6h6l2 2h10v11H3z",
        image: "M3 4h18v16H3zM3 16l5-5 4 4 3-3 6 6M14.5 9a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0 -3 0",
        clip:  "M9 4h6v3H9zM7 5H5v16h14V5h-2"
    })

    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: icon.color
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.paths[icon.name] ?? "" }
        }
    }
}
