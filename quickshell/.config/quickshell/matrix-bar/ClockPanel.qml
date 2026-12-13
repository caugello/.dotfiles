import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Clock widget (design "// time" + calendar + weather):
// big clock, month calendar with ISO weeks (click a day = copy its date),
// Open-Meteo weather for the coordinates in ~/.config/matrix/config.json.
Popover {
    id: panel
    panel: "clock"
    cardWidth: 440

    SystemClock { id: clock; precision: panel.shown ? SystemClock.Seconds : SystemClock.Minutes }

    property int monthOffset: 0
    onShownChanged: if (shown) { monthOffset = 0; weather.maybeFetch() }

    readonly property string tzLabel: {
        const off = -clock.date.getTimezoneOffset()
        const sign = off >= 0 ? "+" : "-"
        const a = Math.abs(off)
        return "UTC" + sign + String(Math.floor(a / 60)).padStart(2, "0") + ":" + String(a % 60).padStart(2, "0")
    }

    function copy(text) { Ui.run("printf %s " + JSON.stringify(text) + " | wl-copy") }
    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
        const day = t.getUTCDay() || 7
        t.setUTCDate(t.getUTCDate() + 4 - day)
        const y0 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1))
        return Math.ceil(((t - y0) / 86400000 + 1) / 7)
    }

    // ── weather (Open-Meteo, no key) ──
    QtObject {
        id: weather
        property var data: null
        property real fetchedAt: 0
        property string error: ""
        readonly property var cfg: Config.weather
        readonly property bool imperial: cfg?.units === "imperial"

        function maybeFetch() {
            if (!cfg || cfg.latitude === undefined) return
            if (Date.now() - fetchedAt < 15 * 60000 && data) return
            const url = "https://api.open-meteo.com/v1/forecast?latitude=" + cfg.latitude + "&longitude=" + cfg.longitude
                + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
                + "&timezone=auto&forecast_days=4"
                + (imperial ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "")
            fetcher.command = ["curl", "-sf", "--max-time", "8", url]
            fetcher.running = true
        }
        function describe(code) {
            if (code === 0) return ["sun", "Clear"]
            if (code <= 2) return ["csun", "Partly cloudy"]
            if (code === 3) return ["cloud", "Overcast"]
            if (code <= 48) return ["fog", "Fog"]
            if (code <= 57) return ["rain", "Drizzle"]
            if (code <= 67) return ["rain", "Rain"]
            if (code <= 77) return ["snow", "Snow"]
            if (code <= 82) return ["rain", "Showers"]
            if (code <= 86) return ["snow", "Snow showers"]
            return ["storm", "Thunderstorm"]
        }
    }
    Process {
        id: fetcher
        stdout: StdioCollector {
            onStreamFinished: {
                try { weather.data = JSON.parse(text); weather.fetchedAt = Date.now(); weather.error = "" }
                catch (e) { weather.error = "weather unavailable" }
            }
        }
        onExited: code => { if (code !== 0) weather.error = "weather unavailable" }
    }

    // ── time ──
    Caption { text: "// time" }
    RowLayout {
        spacing: 0
        HudText {
            text: Qt.formatTime(clock.date, "HH:mm")
            color: Theme.green
            font.pixelSize: 64
            font.bold: true
            font.letterSpacing: -2
            layer.enabled: true
            layer.effect: Glow { shadowOpacity: 0.55; blurMax: 24 }
        }
        HudText {
            text: ":" + Qt.formatTime(clock.date, "ss")
            color: Theme.dim
            font.pixelSize: 26
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 10
        }
    }
    HudText {
        text: Qt.formatDate(clock.date, "dddd // dd.MM.yyyy").toUpperCase()
        color: Theme.light
        font.bold: true
        font.letterSpacing: 2
        Layout.topMargin: -8
    }
    HudText {
        text: [weather.cfg?.place, panel.tzLabel, "week " + panel.isoWeek(clock.date)].filter(x => x).join(" · ").toUpperCase()
        color: Theme.dim
    }

    // ── calendar + weather ──
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 16

        ColumnLayout {
            id: cal
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 6
            readonly property date first: new Date(clock.date.getFullYear(), clock.date.getMonth() + panel.monthOffset, 1)
            readonly property var cells: {
                const y = first.getFullYear(), m = first.getMonth()
                const lead = (first.getDay() + 6) % 7          // Monday-first
                const start = new Date(y, m, 1 - lead)
                const out = []
                for (let i = 0; i < 42; i++) {
                    const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
                    if (i % 7 === 0) {
                        if (i >= 35 && d.getMonth() !== m) break
                        out.push({ wk: true, date: d })      // ISO week cell leads each row
                    }
                    out.push({ wk: false, date: d })
                }
                return out
            }

            RowLayout {
                Layout.fillWidth: true
                Caption { text: "// " + Qt.formatDate(cal.first, "MMMM yyyy"); Layout.fillWidth: true }
                Icon {
                    name: "left"; size: 14; color: Theme.mid
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: panel.monthOffset-- }
                }
                HudText {
                    text: "today"
                    visible: panel.monthOffset !== 0
                    color: Theme.dim
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.monthOffset = 0 }
                }
                Icon {
                    name: "right"; size: 14; color: Theme.mid
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: panel.monthOffset++ }
                }
            }

            GridLayout {
                columns: 8
                columnSpacing: 2
                rowSpacing: 2
                Layout.fillWidth: true

                HudText { text: "wk"; color: Theme.border; font.pixelSize: 10; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                Repeater {
                    model: ["M", "T", "W", "T", "F", "S", "S"]
                    HudText { required property var modelData; text: modelData; color: Theme.dim; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                }
                Repeater {
                    model: cal.cells
                    delegate: Item {
                        id: cell
                        required property var modelData
                        readonly property date d: modelData.date
                        readonly property bool today: !modelData.wk && d.toDateString() === clock.date.toDateString()
                        readonly property bool inMonth: d.getMonth() === cal.first.getMonth()
                        readonly property bool weekend: d.getDay() === 0 || d.getDay() === 6
                        Layout.fillWidth: true
                        implicitHeight: 24
                        Rectangle {
                            anchors.fill: parent
                            color: cell.today ? Theme.green : dayMouse.containsMouse ? Theme.dark : "transparent"
                            layer.enabled: cell.today
                            layer.effect: Glow { shadowBlur: 0.6 }
                        }
                        HudText {
                            anchors.centerIn: parent
                            text: cell.modelData.wk ? panel.isoWeek(cell.d) : cell.d.getDate()
                            font.bold: cell.today
                            font.pixelSize: cell.modelData.wk ? 10 : Theme.fontSize
                            color: cell.modelData.wk ? Theme.border
                                 : cell.today ? Theme.bg : !cell.inMonth ? Theme.border : cell.weekend ? Theme.dim : Theme.mid
                        }
                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            enabled: !cell.modelData.wk
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.copy(Qt.formatDate(cell.d, "yyyy-MM-dd"))
                        }
                    }
                }
            }
        }

        // weather column
        ColumnLayout {
            Layout.preferredWidth: 130
            Layout.alignment: Qt.AlignTop
            spacing: 2
            readonly property var cur: weather.data?.current ?? null
            readonly property var desc: cur ? weather.describe(cur.weather_code) : ["cloud", ""]
            readonly property string unit: weather.imperial ? "°F" : "°C"

            Caption { text: "// weather" }
            HudText {
                visible: !weather.cfg
                text: "set weather.latitude/\nlongitude in\n~/.config/matrix/\nconfig.json"
                color: Theme.dim
                font.pixelSize: 10
            }
            HudText { visible: weather.error !== ""; text: weather.error; color: Theme.dim }
            Icon { visible: parent.cur !== null; name: parent.desc[0]; size: 40; Layout.topMargin: 6 }
            HudText {
                visible: parent.cur !== null
                text: Math.round(parent.cur?.temperature_2m ?? 0) + parent.unit
                color: Theme.green
                font.pixelSize: 28
                font.bold: true
            }
            HudText { visible: parent.cur !== null; text: parent.desc[1]; color: Theme.light }
            HudText {
                visible: parent.cur !== null
                text: "feels " + Math.round(parent.cur?.apparent_temperature ?? 0) + "°"
                color: Theme.dim
            }
            HudText {
                visible: parent.cur !== null
                text: "wind " + Math.round(parent.cur?.wind_speed_10m ?? 0) + (weather.imperial ? " mph" : " km/h")
                color: Theme.dim
            }
            HudText { visible: parent.cur !== null; text: "humid " + (parent.cur?.relative_humidity_2m ?? 0) + "%"; color: Theme.dim }
        }
    }

    // ── forecast ──
    RowLayout {
        visible: (weather.data?.daily?.time?.length ?? 0) > 1
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: weather.data?.daily?.time?.slice(1) ?? []
            delegate: Rectangle {
                id: day
                required property var modelData
                required property int index
                readonly property var d: weather.data.daily
                Layout.fillWidth: true
                implicitHeight: 52
                color: "transparent"
                border.color: Theme.border
                border.width: 1
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    Icon { name: weather.describe(day.d.weather_code[day.index + 1])[0]; size: 20; color: Theme.mid }
                    ColumnLayout {
                        spacing: 0
                        HudText { text: Qt.formatDate(new Date(day.modelData + "T12:00"), "ddd").toUpperCase(); color: Theme.dim; font.pixelSize: 10 }
                        HudText { text: Math.round(day.d.temperature_2m_max[day.index + 1]) + "°/" + Math.round(day.d.temperature_2m_min[day.index + 1]) + "°"; color: Theme.mid }
                        HudText {
                            visible: (day.d.precipitation_probability_max?.[day.index + 1] ?? 0) >= 20
                            text: "☂ " + day.d.precipitation_probability_max[day.index + 1] + "%"
                            color: Theme.dim
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }

    // ── actions ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        HudButton { icon: "copy"; label: "Date"; onClicked: panel.copy(Qt.formatDate(clock.date, "yyyy-MM-dd")) }
        HudButton { icon: "copy"; label: "Time"; onClicked: panel.copy(Qt.formatTime(clock.date, "HH:mm")) }
        HudButton { icon: "copy"; label: "ISO"; onClicked: panel.copy(clock.date.toISOString()) }
        HudButton { icon: "refresh"; Layout.fillWidth: false; onClicked: { weather.fetchedAt = 0; weather.maybeFetch() } }
    }
}
