import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons as Commons
import "core"
import "ui"
import "engine/Context.js" as Context
import "engine/Geometry.js" as Geometry
import "engine/Note.js" as Note
import "engine/Markdown.js" as Markdown

// OmaLayer: notes that belong to where you are. Runs inside omarchy-shell;
// listens to Hyprland, reads and writes Markdown files, never polls.
Item {
    id: root

    property var shell: null
    property var manifest: null

    readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/$/, ""))

    Store { id: store; binDir: root.pluginDir + "/bin"; onLoaded: root.maybeWelcome() }
    Desk { id: desk; store: store; binDir: root.pluginDir + "/bin" }
    Theme { id: theme; look: store.settings.look }
    readonly property alias store: store
    readonly property alias desk: desk
    readonly property alias theme: theme

    property bool peeking: false
    property bool keyboardInNote: false     // reported by the card being typed in
    property bool overviewOpen: false

    // ------------------------------------------------------------ placement
    readonly property var placed: store.ready ? Context.visible(store.notes, desk.env) : []
    // The note being edited lives on its own layer (mapped when editing starts,
    // so it gets the keyboard); it stays there until its fold animation is over.
    property string editingShown: ""
    Connections {
        target: store
        function onEditingChanged() {
            if (store.editing) { lingerEdit.stop(); root.editingShown = store.editing }
            else lingerEdit.restart()
        }
    }
    Timer { id: lingerEdit; interval: 320; onTriggered: root.editingShown = store.editing }
    function editIdsOn(monitor) {
        for (var i = 0; i < placed.length; i++)
            if (placed[i].monitor === monitor && placed[i].note.id === editingShown) return [editingShown]
        return []
    }
    function idsOn(monitor, top) {
        var out = []
        for (var i = 0; i < placed.length; i++) {
            var p = placed[i]
            if (p.monitor !== monitor) continue
            if (top !== undefined && p.note.id === editingShown) continue
            var onTop = p.note.mode === "float" || root.peeking
            if (top === undefined || onTop === top) out.push(p.note.id)
        }
        return out
    }
    readonly property var windowIds: store.notes.filter(function (n) { return n.mode === "window" }).map(function (n) { return n.id })

    function hiddenOn(monitor) {
        return store.settings.hideWhenFullscreen && desk.fullscreenOn(monitor) && !root.peeking
    }

    // The part of a monitor notes may use: inside what the bar reserves.
    function areaOf(name, screen) {
        var r = desk.revision
        var reserved = [0, 0, 0, 0]
        var mons = Hyprland.monitors.values
        for (var i = 0; i < mons.length; i++) {
            var ipc = mons[i].lastIpcObject
            if (mons[i].name === name && ipc && ipc.reserved) reserved = ipc.reserved
        }
        var w = screen ? screen.width : 1920, h = screen ? screen.height : 1080
        return { w: Math.max(200, w - reserved[0] - reserved[2]), h: Math.max(200, h - reserved[1] - reserved[3]) }
    }

    function tabSlot(monitor, edge, id, area) {
        var list = []
        for (var i = 0; i < placed.length; i++) {
            var n = placed[i].note
            if (placed[i].monitor !== monitor || n.mode !== "float" || !n.folded) continue
            var e = n.edge === "left" || n.edge === "right" ? n.edge : Geometry.nearestEdge(Geometry.toPixels(n, area), area)
            if (e === edge) list.push(n)
        }
        var slots = Geometry.tabSlots(list, area, { h: theme.tabHeight, gap: 10 })
        return slots[id] !== undefined ? slots[id] : area.h / 2
    }

    function titleOf(id) { var n = store.find(id); return n ? (Note.title(n) || "Empty note") : "" }
    function progressOf(id) {
        var n = store.find(id)
        if (!n || Note.kind(n) !== "checklist") return -1
        var all = (n.body.match(/^\s*[-*+]\s+\[[ xX]\]/gm) || []).length
        var done = (n.body.match(/^\s*[-*+]\s+\[[xX]\]/gm) || []).length
        return all ? done / all : -1
    }

    // ------------------------------------------------------------ actions
    function beginEdit(id) {
        var n = store.find(id)
        if (!n) return
        if (store.editing && store.editing !== id) endEdit(store.editing, false)
        if (n.folded) store.update(id, { folded: false }, true)
        store.editing = id
    }
    function endEdit(id, foldIt) {
        if (store.editing === id) store.editing = ""
        if (store.isEmpty(id)) { store.discard(id); return }
        var n = store.find(id)
        if (foldIt && n && n.mode === "float") fold(id)
        else store.flush()
    }
    function fold(id) {
        var n = store.find(id)
        if (!n) return
        if (store.editing === id) store.editing = ""
        if (store.isEmpty(id)) { store.discard(id); return }
        if (n.mode !== "float") return
        var patch = { folded: true }
        if (n.edge !== "left" && n.edge !== "right") {
            var sc = screenNamed(n.monitor) || screenNamed(desk.focusedMonitor)
            var area = areaOf(sc ? sc.name : "", sc)
            patch.edge = Geometry.nearestEdge(Geometry.toPixels(n, area), area)
        }
        store.update(id, patch, true)
    }
    function unfold(id, edit) {
        store.update(id, { folded: false }, true)
        if (edit) beginEdit(id)
    }
    function trash(id) {
        if (store.editing === id) store.editing = ""
        if (store.isEmpty(id)) store.discard(id)
        else store.trash(id)
    }
    function cycleContext(id) {
        var n = store.find(id)
        if (!n) return
        var c = Context.cycle(n.context, desk.env)
        store.update(id, { context: c, monitor: n.monitor || desk.focusedMonitor }, true)
    }
    function setMode(id, mode) {
        if (store.editing === id) store.editing = ""
        store.update(id, { mode: mode, folded: false, workspace: desk.focusedWorkspace }, true)
    }
    function openLink(url) { if (Markdown.safeLink(url)) Quickshell.execDetached(["xdg-open", url]) }
    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", String(text)])
        notify("Copied", String(text).split("\n")[0].slice(0, 60))
    }
    function notify(title, body) { Quickshell.execDetached(["notify-send", "-a", "OmaLayer", "-t", "1600", "-e", title, body]) }

    function screenNamed(name) {
        var sc = Quickshell.screens
        for (var i = 0; i < sc.length; i++) if (sc[i].name === name) return sc[i]
        return null
    }

    // New notes cascade from the upper right of the focused monitor.
    function newNote(text, ctx, quiet) {
        if (!store.ready) return ""
        var mon = desk.focusedMonitor
        var k = idsOn(mon).length % 8
        var f = placeNew(mon, k, 380, 290)
        var id = store.create({
            context: ctx || Context.forNew(desk.env),
            body: text || "",
            monitor: mon,
            workspace: desk.focusedWorkspace,
            x: f.x, y: f.y, w: f.w, h: f.h,
            color: theme.order[store.notes.length % theme.order.length]
        })
        if (!quiet) beginEdit(id)
        return id
    }

    // A new card: 340×280 px, upper right, each next one a step down-left.
    function placeNew(mon, k, w, h) {
        var sc = screenNamed(mon)
        var area = areaOf(mon, sc)
        var px = { x: area.w - w - 48 - k * 26, y: 40 + k * 34, w: w, h: h }
        return Geometry.toFractions(px, area)
    }

    // Show or fold every floating note here; notes pinned behind are raised
    // for a look (and lowered again) at the same time.
    function toggleAll() {
        var mon = desk.focusedMonitor
        var ids = idsOn(mon)
        var anyOpen = false, anyBehind = false
        for (var i = 0; i < ids.length; i++) {
            var n = store.find(ids[i])
            if (n.mode === "float" && !n.folded) anyOpen = true
            if (n.mode === "behind") anyBehind = true
        }
        if (anyOpen || root.peeking) {
            for (var j = 0; j < ids.length; j++) { var a = store.find(ids[j]); if (a.mode === "float" && !a.folded) fold(a.id) }
            root.peeking = false
        } else {
            for (var k = 0; k < ids.length; k++) { var b = store.find(ids[k]); if (b.mode === "float" && b.folded) store.update(b.id, { folded: false }, false) }
            store.flush()
            root.peeking = anyBehind
        }
    }

    // Capture: the clipboard or the primary selection (the last text you
    // highlighted) becomes a note. Read once, on request, never watched.
    function capture(kind) {
        capturer.kind = kind === "selection" ? "selection" : "clipboard"
        capturer.command = kind === "selection" ? ["wl-paste", "--primary", "--no-newline", "--type", "text"] : ["wl-paste", "--no-newline", "--type", "text"]
        capturer.running = true
    }
    Process {
        id: capturer
        property string kind: "clipboard"
        stdout: StdioCollector {
            onStreamFinished: {
                var t = String(text).slice(0, 20000)
                if (!t.trim()) { root.notify("Nothing to capture", "The " + capturer.kind + " is empty"); return }
                root.newNote(Note.looksLikeCode(t) ? "```\n" + t.replace(/\n+$/, "") + "\n```\n" : t)
            }
        }
    }

    // ------------------------------------------------------------ first run
    function maybeWelcome() {
        // wait until the state is read and we know which monitor has focus
        if (!store.stateReady || !desk.focusedMonitor || !root.screenNamed(desk.focusedMonitor)) { welcomeRetry.restart(); return }
        if (store.state.welcomed) return
        store.setState("welcomed", true)
        if (store.notes.length) return
        var welcomeAt = placeNew(desk.focusedMonitor, 0, 360, 380)
        var id = store.create({
            context: { kind: "global", value: "" },
            monitor: desk.focusedMonitor,
            x: welcomeAt.x, y: welcomeAt.y, w: welcomeAt.w, h: welcomeAt.h, color: "amber",
            body: "# Welcome to OmaLayer\n\nNotes that live where you work.\n\n- [ ] **SUPER + N** — new note, here\n- [ ] **Esc** — fold it into the edge\n- [ ] **SUPER + ALT + N** — show / fold notes\n- [ ] **SUPER + ALT + O** — overview & search\n- [ ] Click the chip up top to pin a note to this workspace, app or git project\n\nDelete me when you're done ×"
        })
    }

    Timer { id: welcomeRetry; interval: 200; onTriggered: root.maybeWelcome() }

    // ------------------------------------------------------------ surfaces
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property var modelData
            NoteLayer { service: root; targetScreen: perScreen.modelData; above: true; ids: root.idsOn(perScreen.modelData.name, true) }
            NoteLayer { service: root; targetScreen: perScreen.modelData; above: false; ids: root.idsOn(perScreen.modelData.name, false) }
            NoteLayer { service: root; targetScreen: perScreen.modelData; above: true; typing: true; ids: root.editIdsOn(perScreen.modelData.name) }
        }
    }
    Variants {
        model: root.windowIds
        delegate: WindowNote {
            required property var modelData
            service: root
            noteId: modelData
        }
    }

    Overview { id: overview; service: root }
    function toggleOverview() { overview.toggle() }

    Shortcuts {
        settings: store.settings
        onNewNote: root.newNote("")
        onToggle: root.toggleAll()
        onOverview: root.toggleOverview()
    }

    // ------------------------------------------------------------ bar widget
    Binding { target: Bridge; property: "ready"; value: store.ready }
    Binding { target: Bridge; property: "here"; value: root.idsOn(desk.focusedMonitor).length }
    Binding { target: Bridge; property: "total"; value: store.notes.length }
    Binding {
        target: Bridge; property: "tooltip"
        value: root.idsOn(desk.focusedMonitor).length + " here · " + store.notes.length + " in all — click for the overview"
    }
    Connections {
        target: Bridge
        function onOverviewRequested() { root.toggleOverview() }
        function onNewRequested() { root.newNote("") }
        function onToggleRequested() { root.toggleAll() }
    }

    // ------------------------------------------------------------ IPC
    // omarchy-shell omalayer <command>
    Commons.ShellIpc {
        target: "omalayer"
        // A note from a script or an agent: shown, never focused.
        function add(text: string): string {
            var t = String(text || "").slice(0, 20000)
            return t.trim() ? root.newNote(t, null, true) : ""
        }
        function write(): void { root.newNote("") }
        function toggle(): void { root.toggleAll() }
        function overview(): void { root.toggleOverview() }
        function capture(kind: string): void { root.capture(kind) }
        function reload(): void { store.rescan(); store.reloadSettings() }
        function fold(id: string): void { root.fold(id) }
        function unfold(id: string): void { root.unfold(id, false) }
        function mode(id: string, mode: string): string {
            if (["float", "behind", "window"].indexOf(mode) < 0) return "mode: float | behind | window"
            if (!store.find(id)) return "no note " + id
            root.setMode(id, mode); return "ok"
        }
        function status(): string {
            return JSON.stringify({
                ready: store.ready, notes: store.notes.length, trashed: store.trashed.length,
                editing: store.editing, keyboard: root.keyboardInNote, peeking: root.peeking, env: desk.env,
                placed: root.placed.map(function (p) { return { id: p.note.id, monitor: p.monitor, mode: p.note.mode, folded: p.note.folded, context: Context.key(p.note.context) } })
            })
        }
    }
}
