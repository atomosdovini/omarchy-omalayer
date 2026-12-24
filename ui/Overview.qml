import QtQuick
import Quickshell
import Quickshell.Wayland
import "../engine/Context.js" as Context
import "../engine/Note.js" as Note
import "../engine/Markdown.js" as Markdown

// Every note at once: searchable, grouped by where it lives, with the trash
// at the end. Enter jumps to a note's workspace and opens it.
PanelWindow {
    id: ov

    required property var service
    readonly property var store: service.store
    readonly property var theme: service.theme

    property bool open: false
    property string query: ""
    property int selected: 0

    function toggle() { open ? close() : show() }
    function show() {
        search.text = ""; query = ""; selected = 0
        store.rescan()
        open = true
        service.overviewOpen = true
        Qt.callLater(function () { search.forceActiveFocus() })
    }
    function close() { open = false; service.overviewOpen = false }

    screen: {
        var sc = Quickshell.screens
        for (var i = 0; i < sc.length; i++) if (sc[i].name === service.desk.focusedMonitor) return sc[i]
        return sc.length ? sc[0] : null
    }
    visible: open || fade.running
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "omalayer-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function matches(n) {
        var q = query.trim().toLowerCase()
        if (!q) return true
        return n.body.toLowerCase().indexOf(q) >= 0 || Context.label(n.context).toLowerCase().indexOf(q) >= 0
    }
    // [{ title, key, notes: [...], trash: bool }]
    readonly property var groups: {
        if (!open) return []
        var here = {}
        var placed = service.placed
        for (var i = 0; i < placed.length; i++) here[placed[i].note.id] = true
        var byKey = {}, order = []
        var hereList = []
        var notes = store.notes.slice().sort(function (a, b) { return a.updated < b.updated ? 1 : -1 })
        for (var j = 0; j < notes.length; j++) {
            var n = notes[j]
            if (!matches(n)) continue
            if (here[n.id]) { hereList.push(n); continue }
            var k = Context.key(n.context)
            if (!byKey[k]) { byKey[k] = []; order.push(k) }
            byKey[k].push(n)
        }
        var out = []
        if (hereList.length) out.push({ title: "Here", notes: hereList, trash: false })
        for (var m = 0; m < order.length; m++) {
            var first = byKey[order[m]][0]
            out.push({ title: Context.label(first.context), kind: first.context.kind, notes: byKey[order[m]], trash: false })
        }
        var dead = store.trashed.filter(matches)
        if (dead.length) out.push({ title: "Recently deleted", notes: dead, trash: true })
        return out
    }
    readonly property var flat: {
        var out = []
        for (var i = 0; i < groups.length; i++) for (var j = 0; j < groups[i].notes.length; j++) out.push({ note: groups[i].notes[j], trash: groups[i].trash })
        return out
    }

    function activate(entry) {
        if (!entry) return
        if (entry.trash) { store.restore(entry.note.id); return }
        var n = entry.note
        var ws = ""
        if (n.context.kind === "workspace") ws = n.context.value
        else if (n.context.kind === "project") {
            var p = store.state.projects || {}
            for (var k in p) if (p[k] === n.context.value) { ws = k; break }
        } else if (n.mode === "window" && n.workspace) ws = n.workspace
        close()
        if (ws && ws.indexOf("special:") !== 0 && /^[A-Za-z0-9 _-]+$/.test(ws))
            Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ workspace = "' + ws + '" })'])
        if (n.mode === "float") service.unfold(n.id, false)
    }

    // ------------------------------------------------------------ scrim
    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, theme.darkTheme ? 0.55 : 0.35)
        opacity: ov.open ? 1 : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: 160 } }
        MouseArea { anchors.fill: parent; onClicked: ov.close() }
    }

    // the sheet everything sits on
    Rectangle {
        anchors.fill: panel
        anchors.margins: -28
        radius: 18
        color: theme.alpha(theme.bg, 0.96)
        border.width: 1
        border.color: theme.alpha(theme.fg, 0.08)
        opacity: panel.opacity
        scale: panel.scale
        MouseArea { anchors.fill: parent }
    }

    Item {
        id: panel
        anchors.fill: parent
        anchors.margins: Math.round(Math.min(parent.width, parent.height) * 0.07)
        opacity: ov.open ? 1 : 0
        scale: ov.open ? 1 : 0.985
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // search
        Row {
            id: top
            anchors { left: parent.left; right: parent.right; top: parent.top }
            spacing: 14
            height: 40
            Text {
                text: "⌕"
                color: theme.accent
                font.family: theme.font
                font.pixelSize: 26
                anchors.verticalCenter: parent.verticalCenter
            }
            TextInput {
                id: search
                width: top.width - 50
                anchors.verticalCenter: parent.verticalCenter
                color: theme.fg
                font.family: theme.font
                font.pixelSize: 24
                selectionColor: theme.alpha(theme.accent, 0.4)
                onTextChanged: { ov.query = text; ov.selected = 0 }
                Text {
                    visible: !search.text
                    text: "Search your notes"
                    color: theme.alpha(theme.fg, 0.35)
                    font: search.font
                }
                Keys.onPressed: function (ev) {
                    var cols = Math.max(1, Math.floor(grid.width / 300))
                    if (ev.key === Qt.Key_Escape) { ev.accepted = true; ov.close() }
                    else if (ev.key === Qt.Key_Down) { ev.accepted = true; ov.selected = Math.min(ov.flat.length - 1, ov.selected + 1) }
                    else if (ev.key === Qt.Key_Up) { ev.accepted = true; ov.selected = Math.max(0, ov.selected - 1) }
                    else if (ev.key === Qt.Key_Tab) { ev.accepted = true; ov.selected = (ov.selected + 1) % Math.max(1, ov.flat.length) }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { ev.accepted = true; ov.activate(ov.flat[ov.selected]) }
                    else if (ev.key === Qt.Key_Delete && ov.flat[ov.selected]) {
                        ev.accepted = true
                        var e = ov.flat[ov.selected]
                        if (e.trash) store.purge(e.note.id); else service.trash(e.note.id)
                    }
                }
            }
        }
        Text {
            id: hint
            anchors { left: parent.left; top: top.bottom; topMargin: 6; leftMargin: 40 }
            text: store.notes.length + " notes  ·  ↑↓ choose  ·  Enter open  ·  Del delete  ·  Esc close"
            color: theme.alpha(theme.fg, 0.42)
            font.family: theme.font
            font.pixelSize: 11
        }

        Flickable {
            id: grid
            anchors { left: parent.left; right: parent.right; top: hint.bottom; bottom: parent.bottom; topMargin: 22 }
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: col
                width: grid.width
                spacing: 26
                Text {
                    visible: ov.flat.length === 0
                    text: ov.query ? "Nothing matches “" + ov.query + "”" : "No notes yet. Press SUPER + N anywhere."
                    color: theme.alpha(theme.fg, 0.5)
                    font.family: theme.font
                    font.pixelSize: 16
                }
                Repeater {
                    model: ov.groups
                    delegate: Column {
                        id: group
                        required property var modelData
                        required property int index
                        width: col.width
                        spacing: 10
                        Text {
                            text: (group.modelData.trash ? "↺  " : group.modelData.kind === "workspace" ? "▣  " : group.modelData.kind === "app" ? "◇  " : group.modelData.kind === "project" ? "⎇  " : group.modelData.title === "Here" ? "●  " : "◎  ") + group.modelData.title
                            color: theme.alpha(theme.fg, 0.75)
                            font.family: theme.font
                            font.pixelSize: 13
                            font.letterSpacing: 0.6
                        }
                        Flow {
                            width: parent.width
                            spacing: 14
                            Repeater {
                                model: group.modelData.notes
                                delegate: Item {
                                    id: tile
                                    required property var modelData
                                    required property int index
                                    readonly property int flatIndex: ov.flat.findIndex(function (e) { return e.note.id === tile.modelData.id })
                                    readonly property bool sel: flatIndex === ov.selected
                                    width: 286; height: 178
                                    opacity: 0
                                    scale: 0.94
                                    Component.onCompleted: appear.start()
                                    ParallelAnimation {
                                        id: appear
                                        NumberAnimation { target: tile; property: "opacity"; to: group.modelData.trash ? 0.6 : 1; duration: 180 }
                                        NumberAnimation { target: tile; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutCubic }
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: theme.radius
                                        color: theme.card(tile.modelData.color)
                                        border.width: tile.sel ? 2 : 1
                                        border.color: tile.sel ? theme.strip(tile.modelData.color) : theme.line(tile.modelData.color)
                                        clip: true
                                        Rectangle {
                                            visible: !theme.paper
                                            width: theme.stripWidth; height: parent.height
                                            color: theme.strip(tile.modelData.color)
                                        }
                                        Text {
                                            anchors { fill: parent; margins: 14; leftMargin: 18 }
                                            textFormat: Text.RichText
                                            wrapMode: Text.Wrap
                                            clip: true
                                            color: theme.ink(tile.modelData.color)
                                            font.family: theme.font
                                            font.pixelSize: 12
                                            text: tile.modelData.body.trim() ? Markdown.render(tile.modelData.body.split("\n").slice(0, 14).join("\n"), theme.md(tile.modelData.color)) : "<i>empty</i>"
                                        }
                                        Text {
                                            anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
                                            text: group.modelData.trash ? "restore ↺" : tile.modelData.mode === "behind" ? "behind" : tile.modelData.mode === "window" ? "window" : ""
                                            color: theme.inkMuted(tile.modelData.color)
                                            font.family: theme.font
                                            font.pixelSize: 10
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: ov.selected = tile.flatIndex
                                        onClicked: ov.activate(ov.flat[tile.flatIndex])
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
