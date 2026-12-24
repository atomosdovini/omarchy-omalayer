.pragma library

// Note geometry: stored as fractions of the monitor, drawn in logical pixels.

var MIN_W = 220
var MIN_H = 140

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function toPixels(note, screen) {
    var w = clamp(Math.round(note.w * screen.w), Math.min(MIN_W, screen.w), screen.w)
    var h = clamp(Math.round(note.h * screen.h), Math.min(MIN_H, screen.h), screen.h)
    var x = clamp(Math.round(note.x * screen.w), 0, screen.w - w)
    var y = clamp(Math.round(note.y * screen.h), 0, screen.h - h)
    return { x: x, y: y, w: w, h: h }
}

function r4(v) { return Math.round(v * 10000) / 10000 }
function toFractions(px, screen) {
    return { x: r4(px.x / screen.w), y: r4(px.y / screen.h), w: r4(px.w / screen.w), h: r4(px.h / screen.h) }
}

// Pull a dropped note flush to the closest edge within `threshold` px.
// `margin` keeps it off the very edge (window gaps). Left/right win over
// top/bottom: only side edges fold into tabs.
function snap(px, screen, threshold, margin) {
    var t = threshold === undefined ? 24 : threshold
    var m = margin || 0
    var x = px.x, y = px.y, edge = ""
    var dl = px.x - m, dr = screen.w - m - (px.x + px.w)
    var dt = px.y - m, db = screen.h - m - (px.y + px.h)
    if (dl <= t && dl <= dr) { x = m; edge = "left" }
    else if (dr <= t) { x = screen.w - m - px.w; edge = "right" }
    if (dt <= t && dt <= db) { y = m; if (!edge) edge = "top" }
    else if (db <= t) { y = screen.h - m - px.h; if (!edge) edge = "bottom" }
    return { x: x, y: y, edge: edge }
}

function nearestEdge(px, screen) {
    return px.x + px.w / 2 < screen.w / 2 ? "left" : "right"
}

// Folded tabs on one edge: centred vertically, in creation order.
function tabSlots(notes, screen, tab) {
    var h = tab && tab.h || 96, gap = tab && tab.gap !== undefined ? tab.gap : 8
    var list = notes.slice().sort(function (a, b) { return String(a.created) < String(b.created) ? -1 : String(a.created) > String(b.created) ? 1 : 0 })
    var total = list.length * h + Math.max(0, list.length - 1) * gap
    var y = Math.round(screen.h / 2 - total / 2)
    var out = {}
    for (var i = 0; i < list.length; i++) { out[list[i].id] = y; y += h + gap }
    return out
}
