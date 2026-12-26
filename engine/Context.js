.pragma library

// Which notes belong on screen right now, and where.
//
// env = {
//   monitors: [names], focusedMonitor, workspaceByMonitor: { mon: wsName },
//   app: focused window class, isTerminal, projectByWorkspace: { ws: gitRoot }
// }

function key(ctx) {
    if (!ctx || !ctx.kind || ctx.kind === "global") return "global"
    return ctx.kind + ":" + (ctx.value || "")
}

function focusedWorkspace(env) {
    return (env.workspaceByMonitor || {})[env.focusedMonitor] || ""
}

function visible(notes, env) {
    var out = []
    var mons = env.monitors || []
    var wsMap = env.workspaceByMonitor || {}
    var projects = env.projectByWorkspace || {}
    var fallback = env.focusedMonitor || mons[0] || ""
    for (var i = 0; i < notes.length; i++) {
        var n = notes[i]
        if (!n || n.mode === "window") continue
        var c = n.context || {}
        if (c.kind === "workspace" || c.kind === "project") {
            for (var j = 0; j < mons.length; j++) {
                var ws = wsMap[mons[j]]
                if (!ws) continue
                if (c.kind === "workspace" ? ws === c.value : projects[ws] === c.value)
                    out.push({ note: n, monitor: mons[j] })
            }
        } else if (c.kind === "app") {
            if (env.app && env.app === c.value) out.push({ note: n, monitor: fallback })
        } else {
            out.push({ note: n, monitor: mons.indexOf(n.monitor) >= 0 ? n.monitor : fallback })
        }
    }
    return out
}

function rememberProject(map, ws, root) {
    var next = {}
    for (var k in map) if (k !== ws) next[k] = map[k]
    if (root) next[ws] = root
    return next
}

function available(env) {
    var ws = focusedWorkspace(env)
    var proj = (env.projectByWorkspace || {})[ws]
    return {
        global: { kind: "global", value: "" },
        workspace: ws ? { kind: "workspace", value: ws } : null,
        app: env.app ? { kind: "app", value: env.app } : null,
        project: proj ? { kind: "project", value: proj } : null
    }
}

function forNew(env) {
    var a = available(env)
    if (env.isTerminal && a.project) return a.project
    return a.workspace || a.global
}

var cycleOrder = ["global", "workspace", "app", "project"]
function cycle(ctx, env) {
    var a = available(env)
    var i = cycleOrder.indexOf(ctx && ctx.kind ? ctx.kind : "global")
    for (var s = 1; s <= cycleOrder.length; s++) {
        var cand = a[cycleOrder[(i + s) % cycleOrder.length]]
        if (cand) return cand
    }
    return a.global
}

function label(ctx) {
    if (!ctx || !ctx.kind || ctx.kind === "global") return "everywhere"
    var v = String(ctx.value || "")
    if (ctx.kind === "project") return v.replace(/\/+$/, "").split("/").pop() || v
    if (ctx.kind === "workspace") {
        if (v.indexOf("special:") === 0) return v.slice(8)
        // Omarchy gives each monitor a block of ten ids (11-20, 21-30...) and the bar shows 1-10
        var n = /^[0-9]+$/.test(v) ? parseInt(v, 10) : 0
        return "workspace " + (n > 10 ? ((n - 1) % 10) + 1 : v)
    }
    return v
}

// One line from bin/omalayer-project: "<workspace>\t<window class>\t<git root or empty>".
// Only a terminal's folder counts; the workspace is the one that window is on.
function parseProject(text, terminalClasses) {
    var line = String(text || "").split("\n")[0]
    var parts = line.split("\t")
    if (parts.length < 3 || !parts[0]) return null
    if ((terminalClasses || []).indexOf(parts[1].toLowerCase()) < 0) return null
    return { ws: parts[0], root: parts.slice(2).join("\t").trim() }
}

// Remembered projects from state.json: only absolute folders survive, so a
// value left by an older version (or edited by hand) can't become a context.
function cleanProjects(raw) {
    var out = {}
    if (!raw || typeof raw !== "object") return out
    for (var ws in raw) {
        var v = raw[ws]
        if (typeof v === "string" && v.charAt(0) === "/" && v.indexOf("\t") < 0 && v.indexOf("\n") < 0) out[ws] = v
    }
    return out
}
