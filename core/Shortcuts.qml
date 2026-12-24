import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../engine/Settings.js" as Settings

// Global shortcuts. The shell registers omalayer:new / toggle / overview with
// Hyprland; the keys are bound for this session only, through `hyprctl eval`,
// and only when nothing else uses them. Nothing is written to the user's
// config. Binds come back after a config reload and go when the plugin does.
Item {
    id: sc

    required property var settings
    signal newNote()
    signal toggle()
    signal overview()

    readonly property var names: ({ new: "new note", toggle: "show or fold notes", overview: "notes overview" })
    property var bound: ({})            // name -> keys we bound
    property var skipped: []            // keys left alone because something else uses them

    GlobalShortcut { appid: "omalayer"; name: "new"; description: "OmaLayer: new note"; onPressed: sc.newNote() }
    GlobalShortcut { appid: "omalayer"; name: "toggle"; description: "OmaLayer: show or fold notes"; onPressed: sc.toggle() }
    GlobalShortcut { appid: "omalayer"; name: "overview"; description: "OmaLayer: overview"; onPressed: sc.overview() }

    function apply() {
        if (!sc.settings.shortcuts) { sc.unbindAll(); return }
        if (!list.running) list.running = true
    }
    Process {
        id: list
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var binds = []
                try { binds = JSON.parse(text) } catch (e) { binds = [] }
                var lua = [], skipped = [], bound = {}
                for (var name in sc.names) {
                    var keys = sc.settings.keys[name]
                    if (sc.bound[name] === keys) { bound[name] = keys; continue }      // ours, still there
                    if (Settings.taken(binds, keys)) { skipped.push(keys); continue }
                    if (Settings.ours(binds, keys)) lua.push('hl.unbind("' + keys + '")')
                    lua.push(Settings.luaBind(keys, name, "OmaLayer: " + sc.names[name]))
                    bound[name] = keys
                }
                sc.skipped = skipped
                if (skipped.length) console.info("omalayer: left alone, already bound:", skipped.join(", "))
                if (lua.length) Quickshell.execDetached(["hyprctl", "eval", lua.join("\n")])
                sc.bound = bound
            }
        }
    }
    function unbindAll() {
        var lua = []
        for (var name in sc.bound) lua.push('hl.unbind("' + sc.bound[name] + '")')
        if (lua.length) Quickshell.execDetached(["hyprctl", "eval", lua.join("\n")])
        sc.bound = ({})
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // A reload drops session binds: put ours back.
            if (event.name === "configreloaded") { sc.bound = ({}); sc.apply() }
        }
    }
    // Rebind only when the keys themselves change.
    readonly property string signature: sc.settings.shortcuts + "|" + sc.settings.keys.new + "|" + sc.settings.keys.toggle + "|" + sc.settings.keys.overview
    property string _applied: ""
    onSignatureChanged: {
        if (sc._applied === "" || sc._applied === sc.signature) return
        sc._applied = sc.signature
        sc.unbindAll()
        rebind.restart()
    }
    Timer { id: rebind; interval: 300; onTriggered: sc.apply() }
    Component.onCompleted: { sc._applied = sc.signature; apply() }
    Component.onDestruction: unbindAll()
}
