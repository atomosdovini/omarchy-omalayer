.pragma library

// Settings live in $XDG_CONFIG_HOME/omalayer/settings.json. Everything has a
// default; anything unknown or malformed is dropped.

var looks = ["ink", "paper"]
var defaultKeys = { new: "SUPER + N", toggle: "SUPER + ALT + N", overview: "SUPER + ALT + O" }

function defaults() {
    return {
        look: "ink",
        shortcuts: true,
        keys: { new: defaultKeys.new, toggle: defaultKeys.toggle, overview: defaultKeys.overview },
        fontSize: 13,
        hideWhenFullscreen: true,
        snap: 24
    }
}

// "SUPER + ALT + N": modifiers and one key name, nothing else.
function validKey(k) { return typeof k === "string" && /^([A-Z]+ \+ )*[A-Za-z0-9_]+$/.test(k.trim()) && k.length < 48 }

function normalize(raw) {
    var d = defaults()
    raw = raw && typeof raw === "object" ? raw : {}
    if (looks.indexOf(raw.look) >= 0) d.look = raw.look
    if (typeof raw.shortcuts === "boolean") d.shortcuts = raw.shortcuts
    if (typeof raw.hideWhenFullscreen === "boolean") d.hideWhenFullscreen = raw.hideWhenFullscreen
    if (typeof raw.fontSize === "number" && isFinite(raw.fontSize)) d.fontSize = Math.round(Math.max(10, Math.min(22, raw.fontSize)))
    if (typeof raw.snap === "number" && isFinite(raw.snap)) d.snap = Math.round(Math.max(0, Math.min(96, raw.snap)))
    var k = raw.keys && typeof raw.keys === "object" ? raw.keys : {}
    for (var name in defaultKeys) if (validKey(k[name])) d.keys[name] = k[name].trim()
    return d
}

function luaBind(keys, name, description) {
    return 'hl.bind("' + keys + '", hl.dsp.global("omalayer:' + name + '"), { description = "' + description + '" })'
}

var MODS = { SHIFT: 1, CAPS: 2, CTRL: 4, CONTROL: 4, ALT: 8, MOD2: 16, MOD3: 32, SUPER: 64, MOD4: 64, WIN: 64, MOD5: 128 }
function hyprKey(keys) {
    var parts = String(keys).split("+").map(function (s) { return s.trim().toUpperCase() }).filter(function (s) { return s })
    var key = parts.pop() || ""
    var mask = 0
    for (var i = 0; i < parts.length; i++) mask |= (MODS[parts[i]] || 0)
    return { mask: mask, key: key }
}

// an OmaLayer bind on these keys that this shell did not make (a previous shell died)
function ours(binds, keys) {
    var want = hyprKey(keys)
    for (var i = 0; i < binds.length; i++) {
        var b = binds[i]
        if ((b.submap || "") === "" && b.modmask === want.mask && String(b.key).toUpperCase() === want.key
                && String(b.description || "").indexOf("OmaLayer:") === 0) return true
    }
    return false
}

function taken(binds, keys) {
    var want = hyprKey(keys)
    for (var i = 0; i < binds.length; i++) {
        var b = binds[i]
        if ((b.submap || "") !== "") continue
        // ours, left behind by a shell that died before it could unbind
        if (String(b.description || "").indexOf("OmaLayer:") === 0) continue
        if (b.modmask === want.mask && String(b.key).toUpperCase() === want.key) return true
    }
    return false
}
