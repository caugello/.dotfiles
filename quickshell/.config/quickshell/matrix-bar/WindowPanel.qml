import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Active-window widget: class/title/pid/state, float · fullscreen · maximize ·
// center · close · force-kill, send to workspace, and copy a ready-made
// hl.window_rule snippet for hyprland.lua.
//   bar: click title = open · middle-click title = close window
Popover {
    id: panel
    panel: "window"
    cardWidth: 400

    property var win: null      // hyprctl activewindow -j

    function refresh() { info.running = true }
    function dsp(expr) { Hyprland.dispatch(expr); refreshLater.restart() }
    function copy(text) { Ui.run("printf %s " + JSON.stringify(text) + " | wl-copy") }

    onShownChanged: if (shown) refresh()
    Timer { id: refreshLater; interval: 200; onTriggered: panel.refresh() }

    Process {
        id: info
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const w = JSON.parse(text); panel.win = w.address ? w : null }
                catch (e) { panel.win = null }
            }
        }
    }

    // workspaces with windows (like the bar) + the first free id as "new"
    readonly property var wsIds: {
        const ids = Hyprland.workspaces.values
            .filter(w => w.id > 0 && ((w.toplevels?.values?.length ?? 0) > 0 || w.id === Hyprland.focusedWorkspace?.id))
            .map(w => w.id)
        let free = 1
        while (ids.includes(free)) free++
        return ids.concat([free]).sort((a, b) => a - b)
    }

    HudText { visible: !panel.win; text: "No focused window"; color: Theme.dim }

    ColumnLayout {
        visible: panel.win !== null
        Layout.fillWidth: true
        spacing: 2
        Caption { text: "// window" }
        HudText {
            text: panel.win?.class ?? ""
            color: Theme.green
            font.bold: true
            font.pixelSize: 14
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        HudText { text: panel.win?.title ?? ""; color: Theme.mid; Layout.fillWidth: true; elide: Text.ElideRight }
        HudText {
            color: Theme.dim
            text: {
                const w = panel.win
                if (!w) return ""
                const flags = [w.floating ? "floating" : "tiled", w.fullscreen ? "fullscreen" : "", w.pinned ? "pinned" : "", w.xwayland ? "xwayland" : ""].filter(x => x)
                return "pid " + w.pid + " · ws " + w.workspace.name + " · " + w.size[0] + "×" + w.size[1] + " · " + flags.join(" · ")
            }
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }

    GridLayout {
        visible: panel.win !== null
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 8
        rowSpacing: 8
        HudButton { icon: "float"; label: "Float"; active: panel.win?.floating ?? false; onClicked: panel.dsp('hl.dsp.window.float({ action = "toggle" })') }
        HudButton { icon: "full"; label: "Full"; active: (panel.win?.fullscreen ?? 0) === 2; onClicked: panel.dsp('hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })') }
        HudButton { icon: "full"; label: "Max"; active: (panel.win?.fullscreen ?? 0) === 1; onClicked: panel.dsp('hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })') }
        HudButton { icon: "center"; label: "Center"; available: panel.win?.floating ?? false; onClicked: panel.dsp("hl.dsp.window.center()") }
        HudButton { icon: "x"; label: "Close"; onClicked: { Ui.openPanel = ""; Hyprland.dispatch("hl.dsp.window.close()") } }
        HudButton { icon: "kill"; label: "Kill"; danger: true; onClicked: { Ui.openPanel = ""; Ui.run("kill -9 " + parseInt(panel.win.pid)) } }
    }

    Caption { visible: panel.win !== null; text: "// send to workspace"; Layout.topMargin: 4 }
    RowLayout {
        visible: panel.win !== null
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: panel.wsIds
            delegate: HudButton {
                required property int modelData
                Layout.fillWidth: false
                implicitWidth: 34
                label: String(modelData)
                active: panel.win?.workspace?.id === modelData
                onClicked: panel.dsp(`hl.dsp.window.move({ workspace = ${modelData} })`)
            }
        }
        Item { Layout.fillWidth: true }
    }

    RowLayout {
        visible: panel.win !== null
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        HudButton { icon: "copy"; label: "Class"; onClicked: panel.copy(panel.win.class) }
        HudButton {
            icon: "copy"
            label: "Window rule"
            onClicked: panel.copy(`hl.window_rule({\n\tname = "${panel.win.class}",\n\tmatch = { class = "^${panel.win.class.replace(/[.^$*+?()[\]{}|\\]/g, "\\\\$&")}$" },\n\n\tfloat = ${panel.win.floating},\n\tsize = "${panel.win.size[0]} ${panel.win.size[1]}",\n})`)
        }
    }
}
