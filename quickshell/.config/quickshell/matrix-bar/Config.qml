pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Private, untracked settings: ~/.config/matrix/config.json
// (template: config.example.json next to this file). Hot-reloads on save.
Singleton {
    id: cfg

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/matrix/config.json"
    property var data: ({})

    // typed accessors with defaults
    readonly property var weather: data?.weather ?? null
    // launcher glyph; mirrored like the film's code rain by default
    readonly property string logo: data?.bar?.logo ?? "ク"
    readonly property bool logoMirror: data?.bar?.logoMirror ?? true
    readonly property bool logoGlitch: data?.bar?.logoGlitch ?? true

    FileView {
        path: cfg.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { cfg.data = JSON.parse(text()) }
            catch (e) { console.warn("matrix config: bad JSON in", cfg.path, e) }
        }
        onLoadFailed: cfg.data = ({})
    }
}
