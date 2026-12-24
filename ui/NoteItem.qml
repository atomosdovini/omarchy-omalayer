import QtQuick
import Quickshell
import Quickshell.Wayland
import "../engine/Geometry.js" as Geometry

// One float/behind note on one screen, inside that screen's NoteLayer: the
// card, or, folded, a slim tab on the screen edge. The layer never moves or
// resizes, so dragging and folding only move items (no jumps); `hit` is the
// part of this note that takes clicks.
Item {
    id: win

    required property var service
    required property string noteId
    required property var targetScreen
    required property var host
    readonly property Region hit: Region { item: win.folded && !win.animating ? tab : cardItem }
    z: editing || live ? 2 : 1

    readonly property var note: service.store.find(noteId)
    readonly property var theme: service.theme
    readonly property bool alive: !!note
    readonly property bool onTop: alive && (note.mode === "float" || service.peeking)
    readonly property bool folded: alive && note.folded && note.mode === "float"
    readonly property bool editing: alive && service.store.editing === noteId
    readonly property bool hidden: !alive || service.hiddenOn(targetScreen ? targetScreen.name : "")

    // the layer covers the monitor's usable area (inside the bar's reserved space)
    readonly property var area: host.width > 0 ? ({ w: host.width, h: host.height }) : service.areaOf(targetScreen ? targetScreen.name : "", targetScreen)
    readonly property var stored: alive ? Geometry.toPixels(note, area) : ({ x: 0, y: 0, w: 260, h: 200 })
    property var live: null                 // geometry while dragging / resizing
    readonly property var cardRect: live || stored
    readonly property string tabEdge: alive && (note.edge === "left" || note.edge === "right") ? note.edge : (alive ? Geometry.nearestEdge(stored, area) : "right")
    readonly property real tabY: service.tabSlot(targetScreen ? targetScreen.name : "", tabEdge, noteId, area)
    property bool tabHover: false
    readonly property real tabW: tabHover ? 240 : 22
    readonly property var tabRect: ({
        x: tabEdge === "left" ? 0 : area.w - tabW,
        y: tabY, w: tabW, h: theme.tabHeight
    })

    property bool animating: false
    onFoldedChanged: { animating = true; settle.restart() }
    Timer { id: settle; interval: 260; onTriggered: win.animating = false }

    visible: !hidden
    // geometry glides (fold, unfold, snap) once the note is in place, never on arrival
    property bool settled: false
    Timer { running: true; interval: 50; onTriggered: win.settled = true }
    onEditingChanged: if (editing) Qt.callLater(cardItem.focusEditor)
    // made while its note is being edited (workspace switch, monitor change): load the text first
    Component.onCompleted: if (editing) Qt.callLater(cardItem.focusEditor)

    // ------------------------------------------------------------ card
    Binding { when: win.editing; target: win.service; property: "keyboardInNote"; value: cardItem.typingHere }
    // Clicked away: stop editing (the text is saved; an empty note goes).
    property bool hadKeyboard: false
    Connections {
        target: cardItem
        function onTypingHereChanged() {
            if (cardItem.typingHere) win.hadKeyboard = true
            else if (win.hadKeyboard && win.editing) { win.hadKeyboard = false; win.service.endEdit(win.noteId, false) }
        }
    }
    NoteCard {
        id: cardItem
        visible: opacity > 0.01
        note: win.alive ? win.note : ({ id: "", body: "", context: { kind: "global" }, color: "amber", mode: "float" })
        theme: win.theme
        fontSize: win.service.store.settings.fontSize
        editing: win.editing
        canFold: win.alive && win.note.mode === "float"
        showShadow: !win.animating

        x: win.folded ? win.tabRect.x : win.cardRect.x
        y: win.folded ? win.tabRect.y : win.cardRect.y
        width: win.folded ? win.theme.tabWidth : win.cardRect.w
        height: win.folded ? win.tabRect.h : win.cardRect.h
        opacity: win.folded ? 0 : 1
        scale: 1
        Behavior on x { enabled: win.settled && !win.live; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: win.settled && !win.live; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: win.settled && !win.live; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: win.settled && !win.live; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: win.folded ? 200 : 140 } }

        onStartEdit: win.service.beginEdit(win.noteId)
        onStopEdit: win.service.endEdit(win.noteId, true)
        onBodyEdited: function (text) { win.service.store.setBody(win.noteId, text) }
        onDragBy: function (dx, dy) {
            var r = win.cardRect
            win.live = { x: Math.max(0, Math.min(win.area.w - r.w, r.x + dx)), y: Math.max(0, Math.min(win.area.h - r.h, r.y + dy)), w: r.w, h: r.h }
        }
        onDragDone: win.commitGeometry(true)
        onResizeBy: function (dw, dh) {
            var r = win.cardRect
            win.live = { x: r.x, y: r.y, w: Math.max(220, Math.min(win.area.w - r.x, r.w + dw)), h: Math.max(140, Math.min(win.area.h - r.y, r.h + dh)) }
        }
        onResizeDone: win.commitGeometry(false)
        onFold: win.service.fold(win.noteId)
        onTrash: win.service.trash(win.noteId)
        onCycleContext: win.service.cycleContext(win.noteId)
        onChooseMode: function (m) { win.service.setMode(win.noteId, m) }
        onChooseColor: function (c) { win.service.store.update(win.noteId, { color: c }, true) }
        onOpenLink: function (u) { win.service.openLink(u) }
        onCopyText: function (t) { win.service.copy(t) }
    }

    // Drop: snap to an edge if close, store as fractions of this monitor.
    function commitGeometry(snap) {
        if (!live) return
        var r = live
        var edge = note.edge
        if (snap) {
            var s = Geometry.snap(r, area, service.store.settings.snap, 0)
            r = { x: s.x, y: s.y, w: r.w, h: r.h }
            edge = s.edge
        }
        var f = Geometry.toFractions(r, area)
        service.store.update(noteId, { x: f.x, y: f.y, w: f.w, h: f.h, edge: edge, monitor: targetScreen ? targetScreen.name : "" }, true)
        live = null
    }

    // ------------------------------------------------------------ tab
    Item {
        id: tab
        visible: win.folded || win.animating
        opacity: win.folded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        x: win.tabRect.x
        y: win.tabRect.y
        width: win.tabRect.w
        height: win.tabRect.h

        readonly property bool onLeft: win.tabEdge === "left"
        readonly property color c: win.theme.strip(win.alive ? win.note.color : "amber")

        // the strip, flush with the edge
        Rectangle {
            id: pill
            width: win.tabHover ? 14 : 8
            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            height: parent.height
            x: tab.onLeft ? 0 : parent.width - width
            radius: 4
            color: tab.c
            // square on the screen side
            Rectangle { width: 4; height: parent.height; color: parent.color; x: tab.onLeft ? 0 : parent.width - 4 }
            Rectangle {
                // progress of a checklist, as a lighter fill
                visible: win.alive && win.service.progressOf(win.noteId) >= 0
                width: parent.width
                height: parent.height * Math.max(0, win.service.progressOf(win.noteId))
                anchors.bottom: parent.bottom
                color: Qt.lighter(tab.c, 1.35)
                radius: 4
            }
        }
        // title on hover
        Rectangle {
            visible: win.tabHover
            x: tab.onLeft ? pill.width + 6 : parent.width - pill.width - 6 - width
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(210, peek.implicitWidth + 18)
            height: peek.implicitHeight + 12
            radius: 7
            color: win.theme.card(win.alive ? win.note.color : "amber")
            border.width: 1
            border.color: win.theme.line("amber")
            Text {
                id: peek
                anchors.centerIn: parent
                width: Math.min(192, implicitWidth)
                elide: Text.ElideRight
                text: win.service.titleOf(win.noteId)
                color: win.theme.ink(win.alive ? win.note.color : "amber")
                font.family: win.theme.font
                font.pixelSize: 12
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: win.tabHover = containsMouse && win.folded
            onClicked: win.service.unfold(win.noteId, true)
        }
    }
}
