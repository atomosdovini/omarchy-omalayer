import QtQuick
import Quickshell
import Quickshell.Io
import "../engine/Note.js" as Note
import "../engine/Settings.js" as Settings
import "../engine/Context.js" as Context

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
    // where omalayer-scan lives; it reads note files with size and count limits
    property string binDir: ""
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/omalayer"

    property var notes: []          // live notes, Note objects
    property var ids: []            // their ids; changes only when one comes or goes
    onNotesChanged: {
        var next = notes.map(function (n) { return n.id }).sort()
        if (next.join("\n") === ids.join("\n")) return
        ids = next
        // Touch only the views of notes that came or went: rebuilding them all
        // would re-read every file and replay stale text over fresh edits.
        var want = {}
        for (var i = 0; i < next.length; i++) want[next[i]] = true
        for (var j = viewIds.count - 1; j >= 0; j--) {
            var id = viewIds.get(j).noteId
            if (want[id]) delete want[id]; else viewIds.remove(j)
        }
        for (var nid in want) viewIds.append({ noteId: nid })
    }
    ListModel { id: viewIds }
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
    property var _known: ({})       // id -> last few texts read or written: echoes, stale reloads
    property var _views: ({})       // id -> FileView
    property var _gone: ({})        // ids just trashed: a late save must not bring them back
    function _learn(id, text) { _known[id] = Note.remember(_known[id], text) }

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
            _learn(id, text)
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
    // Deleting writes the note's latest text straight into the trash (a fresh
    // file, so the 30 days count from now), then removes the live file.
    function trash(id) {
        var n = find(id)
        if (!n) return
        saveSoon.stop()
        delete _dirty[id]
        var g = Object.assign({}, _gone); g[id] = true; _gone = g
        _drop(id)
        trashed = [n].concat(trashed.filter(function (t) { return t.id !== id }))
        _writeThen(trashDir + "/" + id + ".md", Note.serialize(n), ["rm", "-f", "--", notesDir + "/" + id + ".md"])
    }
    function restore(id) {
        var n = null
        for (var i = 0; i < trashed.length; i++) if (trashed[i].id === id) n = trashed[i]
        if (!n) return
        trashed = trashed.filter(function (t) { return t.id !== id })
        var g = Object.assign({}, _gone); delete g[id]; _gone = g
        var c = JSON.parse(JSON.stringify(n)); c.folded = false
        c = Note.sanitize(c)
        _learn(id, Note.serialize(c))
        _replace(c)
        _writeThen(notesDir + "/" + id + ".md", Note.serialize(c), ["rm", "-f", "--", trashDir + "/" + id + ".md"])
    }
    // One-shot atomic write; `after` runs only once the file is safely saved.
    Component {
        id: oneShot
        FileView {
            property var after: null
            atomicWrites: true
            printErrors: false
            onSaved: { if (after) store.run(after); destroy() }
            onSaveFailed: { console.warn("omalayer: could not write", path); destroy() }
        }
    }
    function _writeThen(path, text, after) {
        var w = oneShot.createObject(store, { path: path, after: after })
        w.setText(text)
    }
    function purge(id) {
        trashed = trashed.filter(function (t) { return t.id !== id })
        run(["rm", "-f", "--", trashDir + "/" + id + ".md"])
    }

    function run(argv) { Quickshell.execDetached(argv) }

    Timer { id: saveSoon; interval: 250; onTriggered: store.flush() }

    // ------------------------------------------------------------ one view per note
    Instantiator {
        model: viewIds
        delegate: FileView {
            id: view
            required property string noteId
            path: store.notesDir + "/" + noteId + ".md"
            atomicWrites: true
            watchChanges: true
            printErrors: false
            preload: false                       // never read here: omalayer-scan reads with limits
            blockAllReads: true
            onFileChanged: store._readOne(noteId)
            Component.onCompleted: { var v = store._views; v[noteId] = view; store._views = v }
            Component.onDestruction: { var v = store._views; if (v[noteId] === view) delete v[noteId] }
        }
    }

    // A changed note file is read through omalayer-scan --one (regular files
    // only, size limit, checked through the open descriptor). One reader per
    // note, at most four at once, each killed after 3 s; only a run that
    // finished (ends with the marker) is used.
    property var _readers: Note.readQueue(4)
    Component {
        id: readOneProc
        Process {
            id: reader
            property string noteId
            property string got: ""
            property bool streamDone: false
            property int code: -1
            stdout: StdioCollector { onStreamFinished: { reader.got = text; reader.streamDone = true; reader.settle() } }
            onExited: function (exitCode) { reader.code = exitCode; reader.settle() }
            // exit and end of output can arrive in either order
            function settle() {
                if (!streamDone || code < 0) return
                var body = code === 0 ? Note.complete(got) : null
                if (body) store._fromDisk(noteId, body)
                var next = store._readers.finished(noteId)
                if (next) store._startRead(next)
                destroy()
            }
        }
    }
    function _readOne(id) {
        if (!Note.validId(id) || !binDir) return
        if (_readers.request(id)) _startRead(id)
    }
    function _startRead(id) {
        var p = readOneProc.createObject(store, { noteId: id, command: ["timeout", "-k", "1", "3", binDir + "/omalayer-scan", "--one", notesDir + "/" + id + ".md"] })
        p.running = true
    }

    function _fromDisk(id, text) {
        var parsed = Note.parse(text)
        if (!parsed || parsed.id !== id || _gone[id]) return
        var mine = find(id)
        if (!mine) return
        if (Note.serialize(mine) === text) { _learn(id, text); return }
        var verdict = Note.diskVerdict({ text: text, known: _known[id], editing: editing === id, bodyDiffers: parsed.body !== mine.body })
        _learn(id, text)
        if (verdict === "ignore") return
        if (verdict === "conflict") {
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
        // regular files only, size, count and total limits: see bin/omalayer-scan
        // run under a deadline; output without the completion marker is dropped
        command: ["timeout", "-k", "2", "20", store.binDir + "/omalayer-scan", store.notesDir, store.trashDir]
        property string got: ""
        property bool streamDone: false
        property int code: -1
        onStarted: { got = ""; streamDone = false; code = -1 }
        stdout: StdioCollector { onStreamFinished: { scan.got = text; scan.streamDone = true; scan.settle() } }
        onExited: function (exitCode) { scan.code = exitCode; scan.settle() }
        function settle() {
            if (!streamDone || code < 0) return
            var out = code === 0 ? Note.complete(got) : null
            got = ""; code = -1; streamDone = false
            if (out !== null) store._scanned(out)
            else { console.warn("omalayer: note scan did not finish in time; keeping the notes already loaded"); if (!store.ready) store.rescanAgain = true }
            if (store.rescanAgain) { store.rescanAgain = false; running = true }
        }
    }
    function _scanned(out) {
        var chunks = String(out).split("\x1e")
        var live = [], dead = [], seen = {}
        for (var i = 0; i < chunks.length; i++) {
            var c = chunks[i]
            var sep = c.indexOf("\x1f")
            if (sep < 0) continue
            var where = c.slice(0, sep)
            var slash = where.lastIndexOf("/")
            var dir = where.slice(0, slash), file = where.slice(slash + 1)
            var n = Note.parse(c.slice(sep + 1))
            if (!n || n.id !== file) continue           // the id must be the file's own name
            if (dir === store.trashDir) dead.push(n)
            else if (_gone[n.id]) run(["rm", "-f", "--", store.notesDir + "/" + n.id + ".md"])   // a save that raced its delete
            else { live.push(n); seen[n.id] = true; _learn(n.id, c.slice(sep + 1)) }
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
                store.state = { projects: Context.cleanProjects(raw.projects), welcomed: raw.welcomed === true }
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
