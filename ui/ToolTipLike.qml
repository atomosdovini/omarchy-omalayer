import QtQuick

// A tiny hint that appears under its parent after a short hover. Drawn
// inside the note's own surface, so it never needs a popup window.
Rectangle {
    id: t
    property bool show: false
    property string text: ""
    property var theme
    property bool alignRight: false
    visible: opacity > 0 && text !== ""
    opacity: 0
    z: 100
    y: parent ? parent.height + 4 : 0
    x: alignRight && parent ? parent.width - width : 0
    width: label.implicitWidth + 12
    height: label.implicitHeight + 6
    radius: 5
    color: theme ? theme.mix(theme.bg, theme.fg, 0.14) : "#333"
    Text {
        id: label
        anchors.centerIn: parent
        text: t.text
        color: t.theme ? t.theme.fg : "white"
        font.family: t.theme ? t.theme.font : "sans"
        font.pixelSize: 10
    }
    states: State { when: t.show; PropertyChanges { target: t; opacity: 1 } }
    transitions: [
        Transition { to: "*"; SequentialAnimation { PauseAnimation { duration: t.show ? 450 : 0 } NumberAnimation { property: "opacity"; duration: 100 } } }
    ]
}
