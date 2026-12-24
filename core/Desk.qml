import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../engine/Context.js" as Context

// Where you are: the workspace each monitor shows, the focused app, and the
// git project each workspace's terminal was last in. Driven by Hyprland's
// events only; nothing here runs on a timer.
Item {
    id: desk

    required property var store
    property string binDir: ""

    property string app: ""                // focused window class
    property bool isTerminal: false
    property int revision: 0                // bumps on any Hyprland change we care about

    readonly property var terminalClasses: [
        "alacritty", "kitty", "com.mitchellh.ghostty", "ghostty", "foot", "footclient",
        "org.wezfurlong.wezterm", "wezterm", "xterm-256color", "org.gnome.ptyxis", "konsole", "st"
    ]

    readonly property string focusedMonitor: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""

    function wsOf(monitor) {
        if (!monitor) return ""
        var ipc = monitor.lastIpcObject || {}
        var special = ipc.specialWorkspace && ipc.specialWorkspace.name ? String(ipc.specialWorkspace.name) : ""
        if (special) return special
        return monitor.activeWorkspace ? String(monitor.activeWorkspace.name) : ""
    }
    function fullscreenOn(name) {
        var r = desk.revision
        var mons = Hyprland.monitors.values
        for (var i = 0; i < mons.length; i++)
            if (mons[i].name === name) return !!mons[i].activeWorkspace && mons[i].activeWorkspace.hasFullscreen === true
        return false
    }

    readonly property var workspaceByMonitor: {
        var r = desk.revision
        var out = {}
        var mons = Hyprland.monitors.values
        for (var i = 0; i < mons.length; i++) out[mons[i].name] = desk.wsOf(mons[i])
        return out
    }
    readonly property var monitors: {
        var r = desk.revision
        return Hyprland.monitors.values.map(function (m) { return m.name })
    }
    readonly property string focusedWorkspace: workspaceByMonitor[focusedMonitor] || ""

    readonly property var env: ({
        monitors: desk.monitors,
        focusedMonitor: desk.focusedMonitor,
        workspaceByMonitor: desk.workspaceByMonitor,
        app: desk.app,
        isTerminal: desk.isTerminal,
        projectByWorkspace: desk.store.state.projects || {}
    })

    function setApp(cls) {
        desk.app = String(cls || "")
        desk.isTerminal = desk.terminalClasses.indexOf(desk.app.toLowerCase()) >= 0
        if (desk.isTerminal) desk.lookupProject()
    }

    // Ask which repo the focused terminal is in; the answer names the terminal's own workspace.
    function lookupProject() {
        if (!desk.isTerminal || !desk.binDir) return
        if (project.running) { desk._again = true; return }
        project.running = true
    }
    property bool _again: false
    Process {
        id: project
        command: [desk.binDir + "/omalayer-project"]
        stdout: StdioCollector {
            onStreamFinished: {
                var got = Context.parseProject(text, desk.terminalClasses)
                if (!got) return
                var ws = got.ws, root = got.root
                var cur = (desk.store.state.projects || {})[ws] || ""
                if (cur === root) return
                var next = {}
                var old = desk.store.state.projects || {}
                for (var k in old) if (k !== ws) next[k] = old[k]
                if (root) next[ws] = root
                desk.store.setState("projects", next)
            }
        }
        onExited: if (desk._again) { desk._again = false; running = true }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            switch (event.name) {
            case "activewindow": {
                var d = String(event.data || "")
                var comma = d.indexOf(",")
                desk.setApp(comma >= 0 ? d.slice(0, comma) : d)
                break
            }
            case "windowtitlev2":
                // A shell that sets the title on cd tells us the folder may have changed.
                if (desk.isTerminal) desk.lookupProject()
                break
            case "workspace": case "workspacev2": case "focusedmon": case "focusedmonv2":
            case "activespecial": case "activespecialv2": case "monitoradded": case "monitoraddedv2":
            case "monitorremoved": case "monitorremovedv2": case "fullscreen": case "moveworkspace": case "moveworkspacev2":
            case "renameworkspace": case "openwindow": case "closewindow": case "movewindow": case "movewindowv2":
                Hyprland.refreshMonitors()
                desk.revision++
                settle.restart()
                if (event.name.indexOf("workspace") === 0 || event.name.indexOf("focusedmon") === 0) desk.lookupProject()
                break
            }
        }
    }

    // The focused window at start; after that, events tell us.
    Process {
        id: firstWindow
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var w = null
                try { w = JSON.parse(text) } catch (e) { w = null }
                if (w && w["class"] && !desk.app) desk.setApp(w["class"])
            }
        }
    }
    // Monitor details (special workspace, reserved space) arrive a moment
    // after a refresh; look again once they are in.
    Timer { id: settle; interval: 120; onTriggered: desk.revision++ }

    Component.onCompleted: {
        Hyprland.refreshMonitors()
        firstWindow.running = true
        desk.revision++
        settle.restart()
    }
}
