pragma Singleton
import QtQuick

// Shared between the service, which owns everything, and the bar widget, a
// small view of it. Plain data plus request signals.
QtObject {
    property bool ready: false
    property int here: 0            // notes in the current context
    property int total: 0
    property string tooltip: "OmaLayer"

    signal overviewRequested()
    signal newRequested()
    signal toggleRequested()
}
