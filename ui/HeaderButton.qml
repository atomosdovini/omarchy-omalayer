import QtQuick

// A small glyph button for the note header.
Item {
    id: b
    property string glyph: ""
    property string tip: ""
    property var theme
    property color ink: "white"
    signal clicked()
    width: 20; height: 20
    Rectangle {
        anchors.fill: parent
        radius: 5
        color: m.containsMouse ? b.theme.alpha(b.ink, 0.10) : "transparent"
    }
    Text {
        anchors.centerIn: parent
        text: b.glyph
        color: b.ink
        opacity: m.containsMouse ? 1 : 0.55
        font.family: b.theme.font
        font.pixelSize: 14
    }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
    ToolTipLike { show: m.containsMouse; text: b.tip; theme: b.theme; alignRight: true }
}
