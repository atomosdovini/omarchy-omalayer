import QtQuick
import qs.Ui as Ui
import qs.Commons as Commons
import "core"

// The layer mark and the number of notes in this context. Click: overview.
// Middle-click: new note. Right-click: show or fold notes.
Ui.BarWidget {
    id: root
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    Ui.WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: " "
        labelVisible: false
        fixedWidth: root.vertical ? -1 : mark.width + (count.visible ? count.implicitWidth + 6 : 0) + 14
        fixedHeight: root.vertical ? Commons.Style.bar.iconSlot : -1
        tooltipText: Bridge.tooltip
        onPressed: function (b) {
            if (b === Qt.MiddleButton) Bridge.newRequested()
            else if (b === Qt.RightButton) Bridge.toggleRequested()
            else Bridge.overviewRequested()
        }

        Row {
            anchors.centerIn: parent
            spacing: 6
            scale: button.pressScale
            // two offset sheets: a note on a layer
            Item {
                id: mark
                readonly property real s: Commons.Style.bar.iconCanvas
                width: s; height: s
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    x: mark.s * 0.30; y: mark.s * 0.08
                    width: mark.s * 0.62; height: mark.s * 0.62
                    radius: mark.s * 0.12
                    color: "transparent"
                    border.width: Math.max(1, mark.s * 0.09)
                    border.color: button.foreground
                    opacity: 0.55
                }
                Rectangle {
                    x: mark.s * 0.06; y: mark.s * 0.30
                    width: mark.s * 0.62; height: mark.s * 0.62
                    radius: mark.s * 0.12
                    color: button.foreground
                    Rectangle {
                        width: Math.max(2, mark.s * 0.14); height: parent.height
                        color: Commons.Color.accent
                        radius: parent.radius
                    }
                }
            }
            Text {
                id: count
                textFormat: Text.PlainText
                visible: Bridge.here > 0 && !root.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: Bridge.here
                color: button.foreground
                font.family: button.fontFamily
                font.pixelSize: Commons.Style.font.body
            }
        }
    }
}
