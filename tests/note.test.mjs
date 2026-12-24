import { load, test, assert, plain } from "./lib.mjs"
const Note = load("Note.js")
const T = Date.UTC(2026, 11, 24, 10, 15, 0)

test("newId is time-based and unique-ish", () => {
  const a = Note.newId(T, 0.1), b = Note.newId(T, 0.9)
  assert.match(a, /^\d{8}-\d{6}-[a-z0-9]{4}$/)
  assert.notEqual(a, b)
})

test("create fills defaults", () => {
  const n = Note.create({ context: { kind: "workspace", value: "3" } }, T)
  assert.equal(n.mode, "float"); assert.equal(n.folded, false); assert.equal(n.body, "")
  assert.equal(n.context.kind, "workspace"); assert.equal(n.context.value, "3")
  assert.ok(n.w > 0 && n.h > 0)
})

for (const body of ["", "hello", "line\n---\nnot frontmatter\n", "émoji 🧠\n\n\n", "id: fake\nmode: window", "<script>x</script>"]) {
  test("round-trip body " + JSON.stringify(body).slice(0, 30), () => {
    const n = Note.create({ context: { kind: "project", value: "/home/u/my repo" }, body }, T)
    const back = Note.parse(Note.serialize(n))
    assert.equal(back.body, body)
    assert.deepEqual(plain(back.context), { kind: "project", value: "/home/u/my repo" })
    assert.equal(back.id, n.id)
  })
}

test("parse keeps geometry and flags", () => {
  const n = Note.create({ context: { kind: "global", value: "" }, x: 0.25, y: 0.5, w: 0.2, h: 0.3, monitor: "DP-1" }, T)
  n.folded = true; n.edge = "left"; n.mode = "behind"; n.color = "sage"
  const b = Note.parse(Note.serialize(n))
  assert.equal(b.x, 0.25); assert.equal(b.h, 0.3); assert.equal(b.monitor, "DP-1")
  assert.equal(b.folded, true); assert.equal(b.edge, "left"); assert.equal(b.mode, "behind"); assert.equal(b.color, "sage")
})

test("parse of a plain markdown file without frontmatter yields null", () => {
  assert.equal(Note.parse("just text"), null)
})

test("sanitize repairs bad values", () => {
  const s = Note.sanitize({ id: "x", mode: "weird", color: "neon", x: 5, y: -1, w: 0, h: 9, context: { kind: "bogus" } })
  assert.equal(s.mode, "float"); assert.equal(s.color, Note.palette[0])
  assert.ok(s.x >= 0 && s.x <= 1 && s.y >= 0 && s.y <= 1)
  assert.ok(s.w > 0 && s.w <= 1 && s.h > 0 && s.h <= 1)
  assert.equal(s.context.kind, "global")
})

test("context value cannot inject a newline into frontmatter", () => {
  const n = Note.create({ context: { kind: "app", value: "evil\nmode: window" } }, T)
  const b = Note.parse(Note.serialize(n))
  assert.equal(b.mode, "float")
  assert.equal(b.context.value, "evil mode: window")
})

test("title is the first non-empty line without markdown markers", () => {
  assert.equal(Note.title({ body: "\n# Deploy steps\nmore" }), "Deploy steps")
  assert.equal(Note.title({ body: "- [ ] buy milk" }), "buy milk")
  assert.equal(Note.title({ body: "" }), "")
})

test("kind is inferred", () => {
  assert.equal(Note.kind({ body: "- [ ] a\n- [x] b\nnote" }), "checklist")
  assert.equal(Note.kind({ body: "```js\nconst a = 1\nlet b\n```" }), "code")
  assert.equal(Note.kind({ body: "just a thought" }), "text")
})

test("looksLikeCode spots code, not prose", () => {
  assert.equal(Note.looksLikeCode('await page.click("button")\nawait expect(page).toHaveURL("/d")'), true)
  assert.equal(Note.looksLikeCode("const x = 1;\nif (x) {\n  run()\n}"), true)
  assert.equal(Note.looksLikeCode("git rebase -i HEAD~3"), true)
  assert.equal(Note.looksLikeCode("Buy milk\nCall mom (later)"), false)
  assert.equal(Note.looksLikeCode("Remember: the meeting moved to 3pm."), false)
  assert.equal(Note.looksLikeCode("```\nx = 1\n```"), false)
})

test("smartPaste fences code, leaves prose and code inside a fence alone", () => {
  const code = 'await page.click("x")\nawait page.goto("/")\n'
  assert.equal(Note.smartPaste("# T\n", code), '```\nawait page.click("x")\nawait page.goto("/")\n```\n')
  assert.equal(Note.smartPaste("# T", code), '\n```\nawait page.click("x")\nawait page.goto("/")\n```\n')
  assert.equal(Note.smartPaste("```\n", code), code)
  assert.equal(Note.smartPaste("", "just some words"), "just some words")
})

test("parse rejects ids that are not safe file names", () => {
  const body = (id) => `---\nid: ${id}\ncontext: global\n---\nhi`
  assert.equal(Note.parse(body("../../../code/proj/README")), null)
  assert.equal(Note.parse(body("a/b")), null)
  assert.equal(Note.parse(body("a b")), null)
  assert.equal(Note.parse(body("20261224-100001-gro1")).id, "20261224-100001-gro1")
  assert.equal(Note.parse(body("20261224-100001-gro1-conflict-1798124661189")).id, "20261224-100001-gro1-conflict-1798124661189")
})

test("diskVerdict ignores our own writes and stale reloads, keeps outside edits", () => {
  const known = ["OLD", "NEW"]
  assert.equal(Note.diskVerdict({ text: "NEW", known, editing: false, bodyDiffers: true }), "ignore")
  assert.equal(Note.diskVerdict({ text: "OLD", known, editing: false, bodyDiffers: true }), "ignore")
  assert.equal(Note.diskVerdict({ text: "OUTSIDE", known, editing: false, bodyDiffers: true }), "replace")
  assert.equal(Note.diskVerdict({ text: "OUTSIDE", known, editing: true, bodyDiffers: true }), "conflict")
  assert.equal(Note.diskVerdict({ text: "OUTSIDE", known, editing: true, bodyDiffers: false }), "replace")
})

test("remember keeps the last few texts per note", () => {
  let k = []
  for (const t of ["a", "b", "c", "d", "e", "f"]) k = Note.remember(k, t)
  assert.deepEqual(plain(k), ["c", "d", "e", "f"])
  assert.deepEqual(plain(Note.remember(["a", "b"], "a")), ["b", "a"])
})
