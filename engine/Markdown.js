.pragma library

// A small, safe Markdown → Qt rich text renderer for note cards.
// Everything from the note is escaped first; only tags made here reach Qt.
// Links: http, https and mailto only. Checklist boxes link to "check:<line>",
// code blocks to "copy:<block>"; the card handles those itself.

function esc(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;").replace(/'/g, "&#39;")
}

function safeLink(url) { return /^(https?:\/\/[^\s"'<>]+|mailto:[^\s"'<>]+)$/i.test(String(url)) }

var KEYWORDS = /^(const|let|var|function|return|if|else|for|while|import|from|export|class|def|fn|pub|struct|impl|use|async|await|true|false|null|None|nil|self|this|new|in|of|try|catch|then|do|done|fi|echo|sudo|local|package|type|interface)$/

function highlight(line, th) {
    var out = "", i = 0, n = line.length
    while (i < n) {
        var ch = line[i], rest = line.slice(i)
        var m
        if ((m = /^(\/\/.*|#.*|--\s.*)$/.exec(rest)) && (ch !== "#" || i === 0 || /\s/.test(line[i - 1]))) {
            out += '<span style="color:' + th.comment + '">' + esc(m[1]) + "</span>"; break
        }
        if (ch === '"' || ch === "'" || ch === "`") {
            var j = i + 1
            while (j < n && line[j] !== ch) { if (line[j] === "\\") j++; j++ }
            var s = line.slice(i, Math.min(n, j + 1))
            out += '<span style="color:' + th.string + '">' + esc(s) + "</span>"; i = j + 1; continue
        }
        if ((m = /^[A-Za-z_][A-Za-z0-9_]*/.exec(rest))) {
            out += KEYWORDS.test(m[0]) ? '<span style="color:' + th.keyword + '">' + m[0] + "</span>" : esc(m[0])
            i += m[0].length; continue
        }
        out += esc(ch); i++
    }
    return out
}

function inline(text, th) {
    // Pull out code spans and links before escaping, so their insides stay literal.
    var parts = [], re = /`([^`]+)`|\[([^\]]+)\]\(([^)\s]+)\)|(https?:\/\/[^\s<>()]+[^\s<>().,;:!?'"])/g, last = 0, m
    while ((m = re.exec(text))) {
        parts.push({ t: text.slice(last, m.index) })
        if (m[1] !== undefined) parts.push({ code: m[1] })
        else if (m[2] !== undefined) parts.push(safeLink(m[3]) ? { link: m[3], label: m[2] } : { t: m[0] })
        else parts.push({ link: m[4], label: m[4] })
        last = re.lastIndex
    }
    parts.push({ t: text.slice(last) })
    var out = ""
    for (var i = 0; i < parts.length; i++) {
        var p = parts[i]
        if (p.code !== undefined) out += '<span style="font-family:' + th.mono + ';background-color:' + th.codeBg + '">&nbsp;' + esc(p.code) + "&nbsp;</span>"
        else if (p.link !== undefined) out += '<a href="' + esc(p.link) + '" style="color:' + th.accent + ';text-decoration:none">' + emph(esc(p.label)) + "</a>"
        else out += emph(esc(p.t))
    }
    return out
}

function emph(s) {
    return s.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>").replace(/(^|[^*\w])\*([^*\s][^*]*)\*/g, "$1<i>$2</i>")
        .replace(/~~([^~]+)~~/g, "<s>$1</s>")
}

function render(body, th) {
    var lines = String(body || "").split("\n")
    var html = [], inFence = false, block = -1, code = []
    function closeFence() {
        html.push('<table width="100%" cellpadding="6" cellspacing="0" style="background-color:' + th.codeBg + '"><tr><td>'
            + '<p align="right" style="margin:0"><a href="copy:' + block + '" style="color:' + th.muted + ';text-decoration:none;font-size:small">copy</a></p>'
            + '<pre style="font-family:' + th.mono + ';margin:0;white-space:pre-wrap">' + code.join("<br>") + "</pre></td></tr></table>")
        code = []
    }
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i], m
        if (/^\s*```/.test(l)) {
            if (inFence) { closeFence(); inFence = false }
            else { inFence = true; block++ }
            continue
        }
        if (inFence) { code.push(highlight(l, th) || "&nbsp;"); continue }
        if ((m = /^(\s*)[-*+]\s+\[([ xX])\]\s?(.*)$/.exec(l))) {
            var done = m[2] !== " "
            html.push('<p style="margin:0">' + m[1].replace(/ /g, "&nbsp;") + '<a href="check:' + i + '" style="text-decoration:none;color:' + (done ? th.muted : th.accent) + '">'
                + (done ? "■" : "□") + "</a>&nbsp;" + (done ? '<span style="color:' + th.muted + '"><s>' + inline(m[3], th) + "</s></span>" : inline(m[3], th)) + "</p>")
        } else if ((m = /^(#{1,3})\s+(.*)$/.exec(l))) {
            var size = ["x-large", "large", "medium"][m[1].length - 1]
            html.push('<p style="margin:0;font-size:' + size + ';font-weight:600">' + inline(m[2], th) + "</p>")
        } else if ((m = /^\s*[-*+]\s+(.*)$/.exec(l))) {
            html.push('<p style="margin:0">•&nbsp;' + inline(m[1], th) + "</p>")
        } else if ((m = /^>\s?(.*)$/.exec(l))) {
            html.push('<p style="margin:0;color:' + th.muted + '">▍' + inline(m[1], th) + "</p>")
        } else if (!l.trim()) {
            html.push('<p style="margin:0">&nbsp;</p>')
        } else {
            html.push('<p style="margin:0">' + inline(l, th) + "</p>")
        }
    }
    if (inFence) closeFence()
    return html.join("")
}

function toggleCheck(body, n) {
    var lines = String(body).split("\n")
    if (n < 0 || n >= lines.length) return body
    var m = /^(\s*[-*+]\s+\[)([ xX])(\].*)$/.exec(lines[n])
    if (!m) return body
    lines[n] = m[1] + (m[2] === " " ? "x" : " ") + m[3]
    return lines.join("\n")
}

function codeBlock(body, n) {
    var lines = String(body).split("\n"), block = -1, inFence = false, out = []
    for (var i = 0; i < lines.length; i++) {
        if (/^\s*```/.test(lines[i])) {
            if (inFence && block === n) return out.join("\n")
            inFence = !inFence
            if (inFence) block++
            continue
        }
        if (inFence && block === n) out.push(lines[i])
    }
    return block === n ? out.join("\n") : ""
}
