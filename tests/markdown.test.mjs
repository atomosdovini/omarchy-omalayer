import { load, test, assert } from "./lib.mjs"
const M = load("Markdown.js")
const th = { fg: "#ddd", muted: "#888", accent: "#7aa2f7", codeBg: "#111", mono: "monospace", keyword: "#c0a", string: "#9c6", comment: "#666" }

test("html is escaped", () => {
  const h = M.render("<script>alert(1)</script> & co", th)
  assert.ok(!h.includes("<script>")); assert.ok(h.includes("&lt;script&gt;")); assert.ok(h.includes("&amp; co"))
})

test("safe links become anchors, others stay text", () => {
  assert.equal(M.safeLink("https://a.b/c"), true)
  assert.equal(M.safeLink("mailto:x@y.z"), true)
  assert.equal(M.safeLink("javascript:alert(1)"), false)
  assert.equal(M.safeLink("file:///etc/passwd"), false)
  const h = M.render("see https://omarchy.org and [docs](https://x.y/d) and [bad](javascript:alert(1))", th)
  assert.ok(h.includes('<a href="https://omarchy.org"'))
  assert.ok(h.includes('<a href="https://x.y/d"'))
  assert.ok(!h.includes('href="javascript'))
})

test("checklist lines render as clickable boxes pointing at their line", () => {
  const h = M.render("title\n- [ ] one\n- [x] two", th)
  assert.ok(h.includes('href="check:1"')); assert.ok(h.includes('href="check:2"'))
  assert.ok(h.includes("☐")); assert.ok(h.includes("☑"))
})

test("toggleCheck flips exactly one line", () => {
  assert.equal(M.toggleCheck("a\n- [ ] one\n- [x] two", 1), "a\n- [x] one\n- [x] two")
  assert.equal(M.toggleCheck("a\n- [ ] one\n- [x] two", 2), "a\n- [ ] one\n- [ ] two")
  assert.equal(M.toggleCheck("a\nplain", 1), "a\nplain")
})

test("code blocks get a copy link and their exact text back", () => {
  const body = "x\n```js\nconst a = \"<b>\" // hi\n  return a\n```\ny\n```\nsecond\n```"
  const h = M.render(body, th)
  assert.ok(h.includes('href="copy:0"')); assert.ok(h.includes('href="copy:1"'))
  assert.ok(!h.includes("<b>\""))
  assert.equal(M.codeBlock(body, 0), "const a = \"<b>\" // hi\n  return a")
  assert.equal(M.codeBlock(body, 1), "second")
  assert.equal(M.codeBlock(body, 5), "")
})

test("code keywords, strings and comments are coloured", () => {
  const h = M.render("```\nconst a = 'x' // c\n```", th)
  assert.ok(h.includes('color:#c0a">const'))
  assert.ok(h.includes('color:#9c6">&#39;x&#39;') || h.includes("color:#9c6\">'x'"))
  assert.ok(h.includes('color:#666">// c'))
})

test("headings, bold, italic and inline code", () => {
  const h = M.render("# Big\n**b** *i* `c`", th)
  assert.ok(h.includes("<b>b</b>")); assert.ok(h.includes("<i>i</i>")); assert.ok(h.includes("font-family:monospace"))
  assert.ok(/font-size:[^"]*">Big/.test(h))
})

test("unterminated fence still renders and copies", () => {
  assert.equal(M.codeBlock("```\nabc", 0), "abc")
})
