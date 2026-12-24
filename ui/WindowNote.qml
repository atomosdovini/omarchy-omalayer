import QtQuick
import Quickshell

// A note as a real window: Hyprland tiles it, moves it between workspaces,
// lists it in alt-tab. The card inside is the same one floating notes use.
FloatingWindow {
    id: win

    required property var service
    required property string noteId
    readonly property var note: service.store.find(noteId)
    readonly property bool alive: !!note

    title: "OmaLayer — " + (alive ? (service.titleOf(noteId) || "note") : "note")
    color: alive ? service.theme.card(note.color) : "transparent"
    implicitWidth: 380
    implicitHeight: 320
    visible: alive

    NoteCard {
        id: cardItem
        anchors.fill: parent
        note: win.alive ? win.note : ({ id: "", body: "", context: { kind: "global" }, color: "amber", mode: "window" })
        theme: win.service.theme
        fontSize: win.service.store.settings.fontSize
        editing: win.service.store.editing === win.noteId
        canFold: false
        showShadow: false
        onStartEdit: { win.service.beginEdit(win.noteId); Qt.callLater(cardItem.focusEditor) }
        onStopEdit: win.service.endEdit(win.noteId, false)
        onBodyEdited: function (text) { win.service.store.setBody(win.noteId, text) }
        onTrash: win.service.trash(win.noteId)
        onCycleContext: win.service.cycleContext(win.noteId)
        onChooseMode: function (m) { win.service.setMode(win.noteId, m) }
        onChooseColor: function (c) { win.service.store.update(win.noteId, { color: c }, true) }
        onOpenLink: function (u) { win.service.openLink(u) }
        onCopyText: function (t) { win.service.copy(t) }
    }
}
