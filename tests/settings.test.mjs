import { load, test, assert, plain } from "./lib.mjs"
const S = load("Settings.js")

test("defaults", () => {
  const d = plain(S.defaults())
  assert.equal(d.look, "ink")
  assert.deepEqual(d.keys, { new: "SUPER + N", toggle: "SUPER + ALT + N", overview: "SUPER + ALT + O" })
  assert.equal(d.shortcuts, true); assert.equal(d.fontSize, 13); assert.equal(d.hideWhenFullscreen, true)
})

test("normalize keeps valid values and drops junk", () => {
  const s = plain(S.normalize({ look: "paper", fontSize: 99, keys: { new: "SUPER + J", toggle: 5 }, shortcuts: false, extra: 1 }))
  assert.equal(s.look, "paper"); assert.equal(s.fontSize, 22); assert.equal(s.shortcuts, false)
  assert.equal(s.keys.new, "SUPER + J"); assert.equal(s.keys.toggle, "SUPER + ALT + N")
  assert.equal(s.extra, undefined)
})

test("key strings with shell or Lua metacharacters are rejected", () => {
  const s = plain(S.normalize({ keys: { new: 'SUPER + N") os.execute("rm' } }))
  assert.equal(s.keys.new, "SUPER + N")
})

test("normalize of a bad look falls back", () => {
  assert.equal(S.normalize({ look: "neon" }).look, "ink")
})

test("luaBind builds a global-shortcut bind for Hyprland", () => {
  assert.equal(S.luaBind("SUPER + ALT + N", "toggle", "OmaLayer: fold notes"), 'hl.bind("SUPER + ALT + N", hl.dsp.global("omalayer:toggle"), { description = "OmaLayer: fold notes" })')
})

test("hyprKey gives the modmask and key that hyprctl binds -j reports", () => {
  assert.deepEqual(plain(S.hyprKey("SUPER + ALT + N")), { mask: 72, key: "N" })
  assert.deepEqual(plain(S.hyprKey("SUPER + SHIFT + CTRL + PERIOD")), { mask: 69, key: "PERIOD" })
})

test("taken finds a conflicting bind", () => {
  const binds = [{ modmask: 64, key: "N", submap: "" }, { modmask: 72, key: "O", submap: "" }]
  assert.equal(S.taken(binds, "SUPER + N"), true)
  assert.equal(S.taken(binds, "SUPER + ALT + N"), false)
  assert.equal(S.taken([{ modmask: 64, key: "n", submap: "" }], "SUPER + N"), true)
})

test("our own bind left by a crashed shell is not 'taken'", () => {
  const binds = [{ modmask: 64, key: "N", submap: "", description: "OmaLayer: new note" }]
  assert.equal(S.taken(binds, "SUPER + N"), false)
  assert.equal(S.taken([{ modmask: 64, key: "N", submap: "", description: "Editor" }], "SUPER + N"), true)
})

test("ours spots a stale OmaLayer bind so it is replaced, not doubled", () => {
  const binds = [{ modmask: 72, key: "N", submap: "", description: "OmaLayer: show or fold notes" }]
  assert.equal(S.ours(binds, "SUPER + ALT + N"), true)
  assert.equal(S.ours(binds, "SUPER + N"), false)
})
