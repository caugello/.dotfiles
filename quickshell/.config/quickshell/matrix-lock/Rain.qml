import QtQuick

// Digital rain: one glyph per column per tick, previous frame faded by a
// translucent black wash — the classic trail effect. Mirrored half-width
// katakana + digits, bright head, ~20 fps.
Canvas {
    id: rain
    property int cell: 18
    property bool running: visible
    readonly property string glyphs: Theme.katakana + "0123456789Z:・=*+-<>¦"
    property var drops: []

    renderStrategy: Canvas.Threaded
    renderTarget: Canvas.FramebufferObject

    function reset() {
        if (!available) return
        const cols = Math.ceil(width / cell)
        const d = []
        for (let i = 0; i < cols; i++) d.push(-Math.floor(Math.random() * height / cell))
        drops = d
        const ctx = getContext("2d")
        if (ctx) { ctx.fillStyle = "#000000"; ctx.fillRect(0, 0, width, height) }
    }
    onAvailableChanged: reset()
    onWidthChanged: reset()
    onHeightChanged: reset()

    onPaint: {
        const ctx = getContext("2d")
        if (!ctx) return
        ctx.fillStyle = "rgba(0, 0, 0, 0.10)"
        ctx.fillRect(0, 0, width, height)
        ctx.font = "bold " + (cell - 2) + "px '" + Theme.cjkFont + "'"
        ctx.textAlign = "center"
        const rows = height / cell
        for (let i = 0; i < drops.length; i++) {
            const y = drops[i]
            if (y >= 0) {
                const ch = glyphs.charAt(Math.floor(Math.random() * glyphs.length))
                const x = i * cell + cell / 2
                // mirrored glyph, like the film's code
                ctx.save()
                ctx.translate(x, y * cell)
                ctx.scale(-1, 1)
                ctx.fillStyle = Math.random() < 0.08 ? "#CCFFD8" : "#00FF41"
                ctx.globalAlpha = 0.55 + Math.random() * 0.45
                ctx.fillText(ch, 0, 0)
                ctx.restore()
            }
            drops[i] = (y > rows && Math.random() > 0.975) ? -Math.floor(Math.random() * 20) : y + 1
        }
        ctx.globalAlpha = 1
    }

    Timer {
        interval: 50
        repeat: true
        running: rain.running && rain.available
        onTriggered: rain.requestPaint()
    }
}
