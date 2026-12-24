import QtQuick
import Quickshell
import Quickshell.Io
import "../engine/Note.js" as Note
import "../engine/Settings.js" as Settings

// Persistence.
//   $XDG_DATA_HOME/omalayer/notes/<id>.md   one Markdown file per note
//   $XDG_DATA_HOME/omalayer/trash/<id>.md   deleted notes, kept 30 days
//   $XDG_DATA_HOME/omalayer/index           touched by the CLI: rescan
//   $XDG_CONFIG_HOME/omalayer/settings.json watched, hand edits apply live
//   $XDG_STATE_HOME/omalayer/state.json     remembered projects, first run
//
// Each loaded note has its own FileView: atomic writes (QSaveFile, which
// syncs before the rename) and a watch, so an edit made in any editor shows
// up live. While a note is being typed in, the card owns it: a change on
// disk at that moment is kept as a separate conflict note.
Item {
    id: store

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")) + "/omalayer"
    readonly property string notesDir: dataDir + "/notes"
    readonly property string trashDir: dataDir + "/trash"
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")) + "/omalayer"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/omalayer"

    property var notes: []          // live notes, Note objects
    property var ids: []            // their ids; changes only when one comes or goes
    onNotesChanged: {
        var next = notes.map(function (n) { return n.id }).sort()
        if (next.join("\n") !== ids.join("\n")) ids = next
    }
    property var trashed: []        // notes in the trash
    property bool ready: false
    property string editing: ""     // id of the note being typed in
    property var settings: Settings.defaults()
    property var state: ({ projects: {}, welcomed: false })
    property bool stateReady: false

    signal loaded()

    // ------------------------------------------------------------ lookups
    function find(id) {
        for (var i = 0; i < notes.length; i++) if (notes[i].id === id) return notes[i]
        return null
    }
    function _replace(note) {
        var out = []
        var hit = false
        for (var i = 0; i < notes.length; i++) {
            if (notes[i].id === note.id) { out.push(note); hit = true }
            else out.push(notes[i])
        }
        if (!hit) out.push(note)
        notes = out
    }
    function _drop(id) { notes = notes.filter(function (n) { return n.id !== id }) }

    // ------------------------------------------------------------ edits
    property var _dirty: ({})
    property var _written: ({})     // id -> text we last wrote, to ignore our own echoes
    property var _views: ({})       // id -> FileView

    function create(opts) {
        var n = Note.create(opts, Date.now())
        while (find(n.id)) n.id = Note.newId(Date.now())
        _replace(n)
        _markDirty(n.id, true)
        return n.id
    }
    function update(id, patch, now) {
        var n = find(id)
        if (!n) return
        var c = JSON.parse(JSON.stringify(n))
        for (var k in patch) c[k] = patch[k]
        c.updated = new Date().toISOString()
        _replace(Note.sanitize(c))
        _markDirty(id, now === true)
    }
    function setBody(id, text) { update(id, { body: String(text) }, false) }

    function _markDirty(id, now) {
        var d = Object.assign({}, _dirty); d[id] = true; _dirty = d
        if (now) flush(); else saveSoon.restart()
    }
    function flush() {
        saveSoon.stop()
        for (var id in _dirty) {
            var n = find(id)
            var v = _views[id]
            if (!n) continue
            if (!v) { Qt.callLater(store._retry, id); continue }
            var text = Note.serialize(n)
            _written[id] = text
            v.setText(text)
        }
        _dirty = ({})
    }
    function _retry(id) { if (find(id)) _markDirty(id, true) }

    // An empty note is not worth keeping: it is removed, not trashed.
    function isEmpty(id) { var n = find(id); return !!n && n.body.trim() === "" }
    function discard(id) {
        _drop(id)
        delete _dirty[id]
        run(["rm", "-f", "--", notesDir + "/" + id + ".md"])
    }
    function trash(id) {
        var n = find(id)
        if (!n) return
        flush()
        _drop(id)
        trashed = [n].concat(trashed.filter(function (t) { return t.id !== id }))
        run(["mv", "-f", "--", notesDir + "/" + id + ".md", trashDir + "/" + id + ".md"])
    }
    function restore(id) {
        var n = null
        for (var i = 0; i < trashed.length; i++) if (trashed[i].id === id) n = trashed[i]
        if (!n) return
        trashed = trashed.filter(function (t) { return t.id !== id })
        n.folded = false
        _replace(n)
        run(["mv", "-f", "--", trashDir + "/" + id + ".md", notesDir + "/" + id + ".md"])
        Qt.callLater(function () { store._markDirty(id, true) })
    }
    function purge(id) {
        trashed = trashed.filter(function (t) { return t.id !== id })
        run(["rm", "-f", "--", trashDir + "/" + id + ".md"])
    }

    function run(argv) { Quickshell.execDetached(argv) }

    Timer { id: saveSoon; interval: 250; onTriggered: store.flush() }

    // ------------------------------------------------------------ one view per note
    Instantiator {
        model: store.ids
        delegate: FileView {
            id: view
            required property string modelData
            path: store.notesDir + "/" + modelData + ".md"
            atomicWrites: true
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: store._fromDisk(modelData, text())
            Component.onCompleted: { var v = store._views; v[modelData] = view; store._views = v }
            Component.onDestruction: { var v = store._views; if (v[modelData] === view) delete v[modelData] }
        }
    }

    function _fromDisk(id, text) {
        if (_written[id] === text) return
        var parsed = Note.parse(text)
        if (!parsed || parsed.id !== id) return
        var mine = find(id)
        if (!mine) return
        if (Note.serialize(mine) === text) return
        if (editing === id && parsed.body !== mine.body) {
            // Typed here, changed there: keep both.
            var copy = JSON.parse(JSON.stringify(parsed))
            copy.id = id + "-conflict-" + Date.now()
            copy.x = Math.min(0.9, parsed.x + 0.02); copy.y = Math.min(0.9, parsed.y + 0.02)
            _replace(Note.sanitize(copy))
            _markDirty(copy.id, true)
            _markDirty(id, true)
            return
        }
        _replace(parsed)
    }

    // ------------------------------------------------------------ scanning
    // One process prints every note file, separated by control characters.
    function rescan() { if (!scan.running) scan.running = true; else rescanAgain = true }
    property bool rescanAgain: false
    Process {
        id: scan
        command: ["sh", "-c",
            'mkdir -p "$1" "$2" && find "$2" -maxdepth 1 -name "*.md" -mtime +30 -delete; '
            + 'for d in "$1" "$2"; do for f in "$d"/*.md; do [ -f "$f" ] || continue; printf "\\036%s\\037" "$d"; cat -- "$f"; done; done',
            "sh", store.notesDir, store.trashDir]
        stdout: StdioCollector { onStreamFinished: store._scanned(text) }
        onExited: if (store.rescanAgain) { store.rescanAgain = false; running = true }
    }
    function _scanned(out) {
        var chunks = String(out).split("\x1e")
        var live = [], dead = [], seen = {}
        for (var i = 0; i < chunks.length; i++) {
            var c = chunks[i]
            var sep = c.indexOf("\x1f")
            if (sep < 0) continue
            var dir = c.slice(0, sep)
            var n = Note.parse(c.slice(sep + 1))
            if (!n) continue
            if (dir === store.trashDir) dead.push(n)
            else { live.push(n); seen[n.id] = true }
        }
        // Keep what is being typed, and notes not written yet.
        var merged = []
        for (var j = 0; j < live.length; j++) {
            var mine = find(live[j].id)
            merged.push(mine && (_dirty[mine.id] || editing === mine.id) ? mine : live[j])
        }
        for (var k = 0; k < notes.length; k++)
            if (!seen[notes[k].id] && _dirty[notes[k].id]) merged.push(notes[k])
        notes = merged
        dead.sort(function (a, b) { return a.updated < b.updated ? 1 : -1 })
        trashed = dead
        if (!ready) { ready = true; loaded() }
    }

    FileView {
        path: store.dataDir + "/index"
        watchChanges: true
        printErrors: false
        onFileChanged: store.rescan()
    }

    // ------------------------------------------------------------ settings
    FileView {
        id: settingsFile
        path: store.configDir + "/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            var raw = null
            try { raw = JSON.parse(text()) } catch (e) { raw = null }
            if (raw) store.settings = Settings.normalize(raw)
        }
    }
    // a settings.json created after start is not watched yet: `omalayer reload` reads it
    function reloadSettings() { settingsFile.reload() }
    function setSetting(key, value) {
        var s = JSON.parse(JSON.stringify(store.settings))
        s[key] = value
        store.settings = Settings.normalize(s)
        run(["mkdir", "-p", store.configDir])
        Qt.callLater(function () { settingsFile.setText(JSON.stringify(store.settings, null, 2) + "\n") })
    }

    // ------------------------------------------------------------ state
    // Written only after a clean read or a first run, never after a read error.
    property bool stateWritable: false
    FileView {
        id: stateFile
        path: store.stateDir + "/state.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            var raw = null
            try { raw = JSON.parse(text()) } catch (e) { raw = null }
            if (raw && typeof raw === "object") {
                store.state = { projects: raw.projects && typeof raw.projects === "object" ? raw.projects : {}, welcomed: raw.welcomed === true }
                store.stateWritable = true
            } else if (text().trim() === "") store.stateWritable = true
            else console.warn("omalayer: state.json does not parse; leaving it alone this session")
            store.stateReady = true
        }
        onLoadFailed: function (error) {
            if (error === FileViewError.FileNotFound) store.stateWritable = true
            else console.warn("omalayer: could not read state.json; not writing it this session")
            store.stateReady = true
        }
    }
    function setState(key, value) {
        var s = { projects: store.state.projects, welcomed: store.state.welcomed }
        s[key] = value
        store.state = s
        if (!store.stateWritable) return
        run(["mkdir", "-p", store.stateDir])
        stateWrite.restart()
    }
    Timer { id: stateWrite; interval: 500; onTriggered: stateFile.setText(JSON.stringify(store.state) + "\n") }

    Component.onCompleted: rescan()
    Component.onDestruction: flush()
}
