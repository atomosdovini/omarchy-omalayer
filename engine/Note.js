.pragma library

// A note is a Markdown file with a short frontmatter header:
//
//   ---
//   id: 20261224-101500-a1b2
//   context: workspace 3
//   mode: float
//   ...
//   ---
//   the body, byte for byte
//
// Header values are single-line plain text; the body is never touched.

var palette = ["amber", "sage", "sky", "rose", "lilac", "slate"]
var modes = ["float", "behind", "window"]
var kinds = ["global", "workspace", "app", "project"]
var edges = ["", "left", "right", "top", "bottom"]

function pad(n, w) { var s = String(n); while (s.length < w) s = "0" + s; return s }

function newId(now, rand) {
    var d = new Date(now)
    var r = Math.floor((typeof rand === "number" ? rand : Math.random()) * 1679616)
    return d.getFullYear() + pad(d.getMonth() + 1, 2) + pad(d.getDate(), 2) + "-"
        + pad(d.getHours(), 2) + pad(d.getMinutes(), 2) + pad(d.getSeconds(), 2) + "-"
        + pad(r.toString(36), 4).slice(-4)
}

function oneLine(v) { return String(v === undefined || v === null ? "" : v).replace(/[\r\n]+/g, " ").trim() }
function num(v, lo, hi, dflt) {
    var n = Number(v)
    if (!isFinite(n)) return dflt
    return Math.min(hi, Math.max(lo, n))
}

function sanitize(raw) {
    raw = raw || {}
    var ctx = raw.context || {}
    var kind = kinds.indexOf(ctx.kind) >= 0 ? ctx.kind : "global"
    var w = num(raw.w, 0.02, 1, 0.2)
    var h = num(raw.h, 0.02, 1, 0.25)
    return {
        id: oneLine(raw.id),
        created: oneLine(raw.created),
        updated: oneLine(raw.updated),
        context: { kind: kind, value: kind === "global" ? "" : oneLine(ctx.value) },
        mode: modes.indexOf(raw.mode) >= 0 ? raw.mode : "float",
        folded: raw.folded === true || raw.folded === "true",
        edge: edges.indexOf(raw.edge) >= 0 ? raw.edge : "",
        color: palette.indexOf(raw.color) >= 0 ? raw.color : palette[0],
        monitor: oneLine(raw.monitor),
        workspace: oneLine(raw.workspace),
        x: num(raw.x, 0, 1, 0.4),
        y: num(raw.y, 0, 1, 0.3),
        w: w,
        h: h,
        body: typeof raw.body === "string" ? raw.body : ""
    }
}

function create(opts, now) {
    opts = opts || {}
    var iso = new Date(now).toISOString()
    var n = sanitize({
        id: opts.id || newId(now),
        created: iso, updated: iso,
        context: opts.context, mode: opts.mode, body: opts.body,
        monitor: opts.monitor, workspace: opts.workspace,
        x: opts.x, y: opts.y, w: opts.w, h: opts.h,
        color: opts.color
    })
    return n
}

var order = ["id", "created", "updated", "context", "mode", "folded", "edge", "color", "monitor", "workspace", "x", "y", "w", "h"]

function serialize(note) {
    var n = sanitize(note)
    var out = "---\n"
    for (var i = 0; i < order.length; i++) {
        var k = order[i], v = n[k]
        if (k === "context") v = n.context.kind + (n.context.value ? " " + n.context.value : "")
        else if (typeof v === "number") v = Math.round(v * 10000) / 10000
        out += k + ": " + oneLine(v) + "\n"
    }
    return out + "---\n" + n.body
}

// Ids name files: letters, digits and dashes only (no paths, no dots).
function validId(id) { return /^[A-Za-z0-9-]{1,80}$/.test(String(id || "")) }

// What to do with a note file just read from disk. `known` holds the texts
// this session already read or wrote for it: seeing one again is our own
// echo or a stale reload, never news.
function diskVerdict(o) {
    if ((o.known || []).indexOf(o.text) >= 0) return "ignore"
    if (o.editing && o.bodyDiffers) return "conflict"
    return "replace"
}

function remember(known, text) {
    var k = (known || []).filter(function (t) { return t !== text })
    k.push(text)
    return k.slice(-4)
}

function parse(text) {
    text = String(text || "")
    if (text.indexOf("---\n") !== 0) return null
    var end = text.indexOf("\n---\n", 3)
    var bodyStart
    if (end < 0) {
        if (text.slice(-4) === "\n---") { end = text.length - 4; bodyStart = text.length }
        else return null
    } else bodyStart = end + 5
    var lines = text.slice(4, end).split("\n")
    var raw = {}
    for (var i = 0; i < lines.length; i++) {
        var m = /^([a-z]+):\s?(.*)$/.exec(lines[i])
        if (m) raw[m[1]] = m[2]
    }
    if (!raw.id || !validId(raw.id)) return null
    var c = String(raw.context || "global")
    var sp = c.indexOf(" ")
    raw.context = sp < 0 ? { kind: c, value: "" } : { kind: c.slice(0, sp), value: c.slice(sp + 1) }
    raw.body = text.slice(bodyStart)
    return sanitize(raw)
}

function stripMarkers(line) {
    return line.replace(/^\s*(#{1,6}\s+|[-*+]\s+\[[ xX]\]\s+|[-*+]\s+|>\s+|\d+\.\s+)/, "").replace(/[*_`]/g, "").trim()
}

function title(note) {
    var lines = String(note && note.body || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        if (/^\s*```/.test(lines[i])) continue
        var t = stripMarkers(lines[i])
        if (t) return t
    }
    return ""
}

// Heuristic: most non-empty lines look like code (punctuation endings, calls,
// indentation, keywords, shell commands). Already-fenced text is left alone.
function looksLikeCode(t) {
    t = String(t || "")
    if (/^\s*```/.test(t)) return false
    var lines = t.split("\n").filter(function (l) { return l.trim() !== "" })
    if (!lines.length) return false
    var hits = 0
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i]
        if (/[{};=]\s*$/.test(l) || /^\s{2,}\S/.test(l) || /[A-Za-z_$][\w$.]*\([^)]*\)\s*;?\s*$/.test(l)
                || /^\s*(def|fn|func|function|const|let|var|import|export|from|class|if|for|while|return|await|async|pub|use|#include|\$|git|npm|pnpm|yarn|cargo|cd|ls|docker|kubectl)\b/.test(l)
                || /^\s*[}\])]/.test(l)) hits++
    }
    return hits >= Math.max(1, Math.ceil(lines.length * 0.6))
}

// What to insert when the user pastes `clip` after `before`: code outside a
// fence gets its own fenced block, on its own line.
function smartPaste(before, clip) {
    before = String(before || ""); clip = String(clip || "")
    var fences = (before.match(/^\s*```/gm) || []).length
    if (fences % 2 === 1 || !looksLikeCode(clip)) return clip
    var lead = before === "" || /\n$/.test(before) ? "" : "\n"
    return lead + "```\n" + clip.replace(/\n+$/, "") + "\n```\n"
}

function kind(note) {
    var lines = String(note && note.body || "").split("\n")
    var total = 0, checks = 0, code = 0, inFence = false
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i]
        if (/^\s*```/.test(l)) { inFence = !inFence; continue }
        if (!l.trim()) continue
        total++
        if (inFence) code++
        else if (/^\s*[-*+]\s+\[[ xX]\]/.test(l)) checks++
    }
    if (!total) return "text"
    if (code / total >= 0.6) return "code"
    if (checks / total >= 0.5) return "checklist"
    return "text"
}

// Output of bin/omalayer-scan ends with \035 only when the run finished; a
// run cut short by its deadline is not trusted (null).
function complete(text) {
    text = String(text || "")
    return text.length && text.charAt(text.length - 1) === "\x1d" ? text.slice(0, -1) : null
}

// Live-reload readers: at most one per note (a change during a read asks for
// exactly one more read), and at most `max` at once (the rest wait in order).
// request(id) -> true when the caller should start a read now.
// finished(id) -> the id to start next ("" for none); it counts as running.
function readQueue(max) {
    var running = {}, again = {}, waiting = [], count = 0
    function start(id) { running[id] = true; count++; return id }
    return {
        request: function (id) {
            if (running[id]) { again[id] = true; return false }
            if (count >= max) { if (waiting.indexOf(id) < 0) waiting.push(id); return false }
            start(id); return true
        },
        finished: function (id) {
            if (running[id]) { delete running[id]; count-- }
            if (again[id]) { delete again[id]; return start(id) }
            while (waiting.length) { var next = waiting.shift(); if (!running[next]) return start(next) }
            return ""
        }
    }
}
