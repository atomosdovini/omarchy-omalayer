import { load, test, assert, plain } from "./lib.mjs"
const C = load("Context.js")
const n = (id, kind, value, monitor) => ({ id, context: { kind, value: value || "" }, monitor: monitor || "", mode: "float" })
const env = {
  monitors: ["DP-1", "HDMI-A-1"],
  focusedMonitor: "DP-1",
  workspaceByMonitor: { "DP-1": "3", "HDMI-A-1": "special:scratch" },
  app: "firefox",
  isTerminal: false,
  projectByWorkspace: { "3": "/home/u/code/omalayer" }
}
const ids = r => plain(r).map(x => x.note.id + "@" + x.monitor).sort()

test("key formats every kind", () => {
  assert.equal(C.key({ kind: "global" }), "global")
  assert.equal(C.key({ kind: "workspace", value: "3" }), "workspace:3")
  assert.equal(C.key({ kind: "project", value: "/a b" }), "project:/a b")
})

test("visible places each note on the right monitor", () => {
  const notes = [
    n("g", "global", "", "HDMI-A-1"),
    n("g2", "global", "", "GONE-1"),
    n("w3", "workspace", "3"),
    n("w5", "workspace", "5"),
    n("sp", "workspace", "special:scratch"),
    n("ff", "app", "firefox"),
    n("code", "app", "code"),
    n("p", "project", "/home/u/code/omalayer"),
    n("q", "project", "/elsewhere")
  ]
  assert.deepEqual(ids(C.visible(notes, env)), ["ff@DP-1", "g2@DP-1", "g@HDMI-A-1", "p@DP-1", "sp@HDMI-A-1", "w3@DP-1"].sort())
})

test("window-mode notes are never placed by context", () => {
  const w = n("win", "workspace", "3"); w.mode = "window"
  assert.equal(C.visible([w], env).length, 0)
})

test("rememberProject sets and clears per workspace", () => {
  let m = C.rememberProject({}, "3", "/r")
  assert.deepEqual(plain(m), { "3": "/r" })
  m = C.rememberProject(m, "4", "/s")
  m = C.rememberProject(m, "3", null)
  assert.deepEqual(plain(m), { "4": "/s" })
})

test("forNew prefers the project when a terminal is focused", () => {
  assert.deepEqual(plain(C.forNew(Object.assign({}, env, { isTerminal: true }))), { kind: "project", value: "/home/u/code/omalayer" })
  assert.deepEqual(plain(C.forNew(env)), { kind: "workspace", value: "3" })
})

test("cycle walks global → workspace → app → project, skipping what is unavailable", () => {
  let c = { kind: "global", value: "" }
  c = C.cycle(c, env); assert.equal(C.key(c), "workspace:3")
  c = C.cycle(c, env); assert.equal(C.key(c), "app:firefox")
  c = C.cycle(c, env); assert.equal(C.key(c), "project:/home/u/code/omalayer")
  c = C.cycle(c, env); assert.equal(C.key(c), "global")
  const bare = Object.assign({}, env, { app: "", projectByWorkspace: {} })
  assert.equal(C.key(C.cycle({ kind: "workspace", value: "3" }, bare)), "global")
})

test("label is short and readable", () => {
  assert.equal(C.label({ kind: "project", value: "/home/u/code/omalayer" }), "omalayer")
  assert.equal(C.label({ kind: "workspace", value: "3" }), "workspace 3")
  assert.equal(C.label({ kind: "workspace", value: "special:scratch" }), "scratch")
  assert.equal(C.label({ kind: "global" }), "everywhere")
})

test("label shows Omarchy's per-monitor workspace number, as the bar does", () => {
  assert.equal(C.label({ kind: "workspace", value: "13" }), "workspace 3")
  assert.equal(C.label({ kind: "workspace", value: "20" }), "workspace 10")
  assert.equal(C.label({ kind: "workspace", value: "10" }), "workspace 10")
  assert.equal(C.label({ kind: "workspace", value: "work" }), "workspace work")
})

test("parseProject keeps the workspace the terminal is on, not the one focused later", () => {
  assert.deepEqual(plain(C.parseProject("21\tAlacritty\t/home/u/code/api\n", ["alacritty"])), { ws: "21", root: "/home/u/code/api" })
  assert.deepEqual(plain(C.parseProject("21\tAlacritty\t\n", ["alacritty"])), { ws: "21", root: "" })
  assert.equal(C.parseProject("22\tfirefox\t/home/u/x\n", ["alacritty"]), null)
  assert.equal(C.parseProject("", ["alacritty"]), null)
})

test("cleanProjects keeps only absolute folders, drops stale raw lookups", () => {
  const C = load("Context.js")
  assert.equal(JSON.stringify(C.cleanProjects({ "1": "/home/a/repo", "3": "3\tgoogle-chrome", "5": "", "7": "relative/x", "9": 4 })), '{"1":"/home/a/repo"}')
  assert.equal(JSON.stringify(C.cleanProjects(null)), "{}")
})
