import QtQuick
import QtQuick.Effects
import Quickshell
import "../engine/Markdown.js" as Markdown
import "../engine/Context.js" as Context
import "../engine/Note.js" as Note

// One note as a card: header (drag, context, menu, fold, delete), the body
// rendered as Markdown, or edited as plain text once clicked.
Item {
    id: card

    required property var note
    required property var theme
    property int fontSize: 13
    property bool editing: false
    property bool canFold: true
    property bool menuOpen: false
    property bool showShadow: true

    signal startEdit()
    signal stopEdit()
    signal bodyEdited(string text)
    signal dragBy(real dx, real dy)
    signal dragDone()
    signal resizeBy(real dw, real dh)
    signal resizeDone()
    signal fold()
    signal trash()
    signal cycleContext()
    signal chooseMode(string mode)
    signal chooseColor(string color)
    signal openLink(string url)
    signal copyText(string text)

    readonly property color paperColor: theme.card(note.color)
    readonly property color inkColor: theme.ink(note.color)
    readonly property color stripColor: theme.strip(note.color)

    function contextGlyph(kind) {
        return kind === "workspace" ? "▣" : kind === "app" ? "◇" : kind === "project" ? "⎇" : "◎"
    }

    // ------------------------------------------------------------ shadow + body
    RectangularShadow {
        anchors.fill: surface
        visible: card.showShadow
        radius: surface.radius
        blur: card.theme.paper ? 18 : 22
        offset.y: card.theme.paper ? 5 : 8
        spread: 0
        color: Qt.rgba(0, 0, 0, card.theme.paper ? 0.22 : 0.38)
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: card.theme.radius
        color: card.paperColor
        border.width: card.theme.paper ? 0 : 1
        border.color: card.editing ? card.theme.alpha(card.stripColor, 0.55) : card.theme.line(card.note.color)
        clip: true

        // the strip: what the note folds into
        Rectangle {
            visible: !card.theme.paper
            width: card.theme.stripWidth
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            color: card.stripColor
            radius: 0
        }
        // paper: a darker top band, like a pad's glued edge
        Rectangle {
            visible: card.theme.paper
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 26
            color: Qt.darker(card.paperColor, 1.06)
        }

        // ------------------------------------------------------------ header
        Item {
            id: header
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: card.theme.stripWidth }
            height: 26

            MouseArea {
                id: dragArea
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real px: 0
                property real py: 0
                property bool moved: false
                onPressed: function (m) { px = m.x; py = m.y; moved = false }
                onPositionChanged: function (m) {
                    if (!pressed) return
                    var dx = m.x - px, dy = m.y - py
                    if (!moved && Math.abs(dx) + Math.abs(dy) < 3) return
                    moved = true
                    card.dragBy(dx, dy)
                }
                onReleased: if (moved) card.dragDone()
                onDoubleClicked: if (card.canFold) card.fold()
            }

            Row {
                id: chip
                anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                spacing: 5
                opacity: chipMouse.containsMouse ? 1 : 0.72
                Text {
                    text: card.contextGlyph(card.note.context.kind)
                    color: card.stripColor
                    font.family: card.theme.font
                    font.pixelSize: card.fontSize - 1
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: Context.label(card.note.context)
                    color: card.theme.inkMuted(card.note.color)
                    font.family: card.theme.font
                    font.pixelSize: card.fontSize - 2
                    font.letterSpacing: 0.3
                    elide: Text.ElideMiddle
                    width: Math.min(implicitWidth, header.width - 110)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            MouseArea {
                id: chipMouse
                anchors.fill: chip
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.cycleContext()
                ToolTipLike { show: parent.containsMouse; text: "Ctrl+. — move to another context"; theme: card.theme }
            }

            Row {
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                spacing: 2
                HeaderButton { glyph: "⋯"; theme: card.theme; ink: card.inkColor; onClicked: card.menuOpen = !card.menuOpen; tip: "Placement and colour" }
                HeaderButton { glyph: "–"; visible: card.canFold; theme: card.theme; ink: card.inkColor; onClicked: card.fold(); tip: "Fold to the edge (Esc)" }
                HeaderButton { glyph: "×"; theme: card.theme; ink: card.inkColor; onClicked: card.trash(); tip: "Delete (Ctrl+Shift+Backspace)" }
            }
        }

        // ------------------------------------------------------------ menu
        Rectangle {
            id: menu
            visible: opacity > 0
            opacity: card.menuOpen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            z: 5
            anchors { right: parent.right; top: header.bottom; rightMargin: 8 }
            width: menuCol.implicitWidth + 16
            height: menuCol.implicitHeight + 14
            radius: 8
            color: card.theme.paper ? "#fffdf6" : card.theme.mix(card.theme.bg, card.theme.fg, 0.09)
            border.width: 1
            border.color: card.theme.line(card.note.color)
            Column {
                id: menuCol
                anchors.centerIn: parent
                spacing: 8
                Row {
                    spacing: 4
                    Repeater {
                        model: [["float", "Float"], ["behind", "Behind"], ["window", "Window"]]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool on: card.note.mode === modelData[0]
                            width: modeText.implicitWidth + 14
                            height: 22
                            radius: 6
                            color: on ? card.theme.alpha(card.stripColor, 0.28) : modeMouse.containsMouse ? card.theme.alpha(card.inkColor, 0.08) : "transparent"
                            Text {
                                id: modeText
                                anchors.centerIn: parent
                                text: modelData[1]
                                color: card.inkColor
                                font.family: card.theme.font
                                font.pixelSize: card.fontSize - 2
                            }
                            MouseArea {
                                id: modeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { card.menuOpen = false; card.chooseMode(modelData[0]) }
                            }
                        }
                    }
                }
                Row {
                    spacing: 7
                    anchors.horizontalCenter: parent.horizontalCenter
                    Repeater {
                        model: card.theme.order
                        delegate: Rectangle {
                            required property string modelData
                            width: 14; height: 14; radius: 7
                            color: card.theme.paper ? card.theme.papers[modelData] : card.theme.swatches[modelData]
                            border.width: card.note.color === modelData ? 2 : 1
                            border.color: card.note.color === modelData ? card.inkColor : card.theme.line(modelData)
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -3
                                cursorShape: Qt.PointingHandCursor
                                onClicked: card.chooseColor(parent.modelData)
                            }
                        }
                    }
                }
            }
        }

        // ------------------------------------------------------------ body
        Flickable {
            id: flick
            anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom
                      leftMargin: card.theme.stripWidth + 12; rightMargin: 12; bottomMargin: 10; topMargin: 2 }
            contentHeight: card.editing ? editor.contentHeight + 4 : view.contentHeight + 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Text {
                id: view
                visible: !card.editing
                width: flick.width
                textFormat: Text.RichText
                wrapMode: Text.Wrap
                color: card.inkColor
                linkColor: card.theme.link(card.note.color)
                font.family: card.theme.font
                font.pixelSize: card.fontSize
                lineHeight: 1.15
                text: card.note.body.trim() === ""
                    ? '<span style="color:' + card.theme.inkMuted(card.note.color) + '">Write something…</span>'
                    : Markdown.render(card.note.body, card.theme.md(card.note.color))
                onLinkActivated: function (link) {
                    if (link.indexOf("check:") === 0) card.bodyEdited(Markdown.toggleCheck(card.note.body, parseInt(link.slice(6))))
                    else if (link.indexOf("copy:") === 0) card.copyText(Markdown.codeBlock(card.note.body, parseInt(link.slice(5))))
                    else if (Markdown.safeLink(link)) card.openLink(link)
                }
                HoverHandler { cursorShape: view.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                TapHandler {
                    onTapped: function (ev) { if (!view.linkAt(ev.position.x, ev.position.y)) card.startEdit() }
                }
            }
            // empty space under the text also starts editing
            MouseArea {
                visible: !card.editing
                y: view.contentHeight
                width: flick.width
                height: Math.max(0, flick.height - view.contentHeight)
                cursorShape: Qt.IBeamCursor
                onClicked: card.startEdit()
            }

            TextEdit {
                id: editor
                visible: card.editing
                width: flick.width
                height: Math.max(contentHeight, flick.height)
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                selectByMouse: true
                persistentSelection: true
                color: card.inkColor
                selectionColor: card.theme.alpha(card.stripColor, 0.45)
                selectedTextColor: card.inkColor
                font.family: card.theme.font
                font.pixelSize: card.fontSize
                onCursorRectangleChanged: {
                    var r = cursorRectangle
                    if (r.y < flick.contentY) flick.contentY = r.y
                    else if (r.y + r.height > flick.contentY + flick.height) flick.contentY = r.y + r.height - flick.height
                }
                onTextChanged: if (card.editing && card.seeded && text !== card.note.body) card.bodyEdited(text)
                Keys.onPressed: function (ev) {
                    var ctrl = ev.modifiers & Qt.ControlModifier
                    if (ev.key === Qt.Key_Escape) { ev.accepted = true; card.stopEdit() }
                    else if (ctrl && !(ev.modifiers & Qt.ShiftModifier) && ev.key === Qt.Key_V) {
                        // smart paste: code lands in its own fenced block (Ctrl+Shift+V pastes as is)
                        var clip = String(Quickshell.clipboardText || "")
                        if (!clip) return
                        ev.accepted = true
                        if (selectedText) remove(selectionStart, selectionEnd)
                        var at = cursorPosition
                        var ins = Note.smartPaste(text.slice(0, at), clip)
                        insert(at, ins)
                        cursorPosition = at + ins.length
                    }
                    else if (ctrl && (ev.modifiers & Qt.ShiftModifier) && ev.key === Qt.Key_V) { ev.accepted = true; paste() }
                    else if (ctrl && ev.key === Qt.Key_Period) { ev.accepted = true; card.cycleContext() }
                    else if (ctrl && (ev.modifiers & Qt.ShiftModifier) && ev.key === Qt.Key_Backspace) { ev.accepted = true; card.trash() }
                    else if (ctrl && (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)) {
                        ev.accepted = true
                        var line = text.slice(0, cursorPosition).split("\n").length - 1
                        var pos = cursorPosition
                        var next = Markdown.toggleCheck(text, line)
                        if (next !== text) { text = next; cursorPosition = pos }
                    }
                }
            }
        }

        // ------------------------------------------------------------ resize grip
        MouseArea {
            width: 16; height: 16
            anchors { right: parent.right; bottom: parent.bottom }
            cursorShape: Qt.SizeFDiagCursor
            property real px: 0
            property real py: 0
            onPressed: function (m) { px = m.x; py = m.y }
            onPositionChanged: function (m) { if (pressed) card.resizeBy(m.x - px, m.y - py) }
            onReleased: card.resizeDone()
            Canvas {
                anchors.fill: parent
                opacity: 0.35
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    c.strokeStyle = String(card.inkColor); c.lineWidth = 1
                    for (var i = 0; i < 2; i++) { c.beginPath(); c.moveTo(width - 3 - i * 4, height - 3); c.lineTo(width - 3, height - 3 - i * 4); c.stroke() }
                }
            }
        }
    }

    readonly property bool typingHere: editor.activeFocus && editor.Window.active

    // Called by the host when editing begins, so the cursor lands at the end.
    property bool seeded: false     // the editor holds this note's text (never type over an empty one)
    onEditingChanged: if (!editing) seeded = false
    function focusEditor() {
        editor.text = card.note.body
        card.seeded = true
        editor.cursorPosition = editor.text.length
        editor.forceActiveFocus()
    }
    // Pick up a change that came from elsewhere (checkbox, disk) while editing.
    Connections {
        target: card
        function onNoteChanged() {
            if (card.editing && editor.text !== card.note.body && !editor.activeFocus) editor.text = card.note.body
        }
    }
}
