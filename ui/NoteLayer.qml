import QtQuick
import Quickshell
import Quickshell.Wayland

// All float (or all behind) notes of one screen, on one transparent layer
// that covers the usable area and never moves. Only the notes and their tabs
// take clicks (`mask`); everything else passes through to the windows below.
PanelWindow {
    id: noteLayer

    required property var service
    required property var targetScreen
    required property bool above        // above windows (float) or on the desktop (behind)
    required property var ids
    property bool typing: false         // the layer of the note being edited: takes the keyboard when it appears

    screen: targetScreen
    visible: ids.length > 0 && !service.hiddenOn(targetScreen ? targetScreen.name : "")
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "omalayer"
    WlrLayershell.layer: above ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region { regions: notes.instances.map(function (n) { return n.hit }) }

    Item { id: content; anchors.fill: parent }

    // Variants keeps the item of a note that stays when others come or go
    Variants {
        id: notes
        model: noteLayer.ids
        delegate: NoteItem {
            required property var modelData
            parent: content
            service: noteLayer.service
            noteId: modelData
            targetScreen: noteLayer.targetScreen
            host: noteLayer
        }
    }
}
