import QtQuick
import qs.Commons as Commons

// Colours and type for both looks, derived from the current Omarchy theme.
//   ink   (default): a card in the theme's own colours with a bold coloured
//                    strip down its side. The strip is the signature: folded,
//                    the note *is* its strip, a tab on the screen edge.
//   paper: warm paper in the note's colour, dark ink, a soft lift.
QtObject {
    id: th

    property string look: "ink"
    readonly property bool paper: look === "paper"

    readonly property color fg: Commons.Color.foreground
    readonly property color bg: Commons.Color.background
    readonly property color accent: Commons.Color.accent
    readonly property color muted: Commons.Color.muted
    readonly property string font: Commons.Style.font.family
    readonly property string mono: Commons.Style.font.family
    readonly property bool darkTheme: (bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114) < 0.5

    readonly property var swatches: ({
        amber: "#e2a84b", sage: "#8db38f", sky: "#6fa1d6",
        rose: "#df8796", lilac: "#a68fd8", slate: "#8c98a8"
    })
    readonly property var papers: ({
        amber: "#f7e6b5", sage: "#dcebd6", sky: "#d8e6f5",
        rose: "#f5dade", lilac: "#e5ddf5", slate: "#e3e6ea"
    })
    readonly property var order: ["amber", "sage", "sky", "rose", "lilac", "slate"]

    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    function strip(color) { return swatches[color] || swatches.amber }
    function card(color) { return paper ? (papers[color] || papers.amber) : mix(bg, fg, darkTheme ? 0.045 : 0.025) }
    function ink(color) { return paper ? "#2a2620" : fg }
    function inkMuted(color) { return paper ? "#6b6358" : alpha(fg, 0.55) }
    function line(color) { return paper ? alpha("#2a2620", 0.10) : alpha(fg, 0.10) }
    function code(color) { return paper ? alpha("#2a2620", 0.07) : alpha(fg, 0.06) }
    function link(color) { return paper ? "#1f5fa8" : accent }

    readonly property real radius: paper ? 4 : 10
    readonly property real stripWidth: paper ? 0 : 5
    readonly property real tabWidth: 10
    readonly property real tabHeight: 88

    function md(color) {
        var k = paper ? { keyword: "#8a3ea8", string: "#2f7a3c", comment: "#8a8378" }
                      : { keyword: String(accent), string: String(swatches.sage), comment: String(alpha(fg, 0.45)) }
        return {
            fg: String(ink(color)), muted: String(inkMuted(color)), accent: String(link(color)),
            codeBg: String(code(color)), mono: mono,
            keyword: k.keyword, string: k.string, comment: k.comment
        }
    }
}
