import { load, test, assert, plain } from "./lib.mjs"
const G = load("Geometry.js")
const scr = { w: 2000, h: 1000 }

test("toPixels converts fractions and enforces a minimum size", () => {
  assert.deepEqual(plain(G.toPixels({ x: 0.5, y: 0.5, w: 0.2, h: 0.3 }, scr)), { x: 1000, y: 500, w: 400, h: 300 })
  const small = G.toPixels({ x: 0, y: 0, w: 0.01, h: 0.01 }, scr)
  assert.equal(small.w, 220); assert.equal(small.h, 140)
})

test("toPixels clamps a note that would fall off the screen", () => {
  const p = G.toPixels({ x: 0.95, y: 0.95, w: 0.2, h: 0.3 }, scr)
  assert.equal(p.x + p.w, 2000); assert.equal(p.y + p.h, 1000)
})

test("toFractions is the inverse", () => {
  assert.deepEqual(plain(G.toFractions({ x: 1000, y: 500, w: 400, h: 300 }, scr)), { x: 0.5, y: 0.5, w: 0.2, h: 0.3 })
})

test("snap pulls a note flush to an edge within 24px", () => {
  assert.deepEqual(plain(G.snap({ x: 20, y: 300, w: 300, h: 200 }, scr)), { x: 0, y: 300, edge: "left" })
  assert.deepEqual(plain(G.snap({ x: 2000 - 300 - 10, y: 300, w: 300, h: 200 }, scr)), { x: 1700, y: 300, edge: "right" })
  assert.deepEqual(plain(G.snap({ x: 500, y: 300, w: 300, h: 200 }, scr)), { x: 500, y: 300, edge: "" })
  assert.equal(G.snap({ x: 500, y: 990 - 200, w: 300, h: 200 }, scr).edge, "bottom")
})

test("snap respects a margin (gaps / bar)", () => {
  assert.deepEqual(plain(G.snap({ x: 30, y: 300, w: 300, h: 200 }, scr, 24, 12)), { x: 12, y: 300, edge: "left" })
})

test("nearestEdge picks left or right by the note's centre", () => {
  assert.equal(G.nearestEdge({ x: 100, w: 300 }, scr), "left")
  assert.equal(G.nearestEdge({ x: 1500, w: 300 }, scr), "right")
})

test("tabSlots stacks tabs centred, ordered by creation", () => {
  const notes = [{ id: "b", created: "2" }, { id: "a", created: "1" }, { id: "c", created: "3" }]
  const s = plain(G.tabSlots(notes, scr, { h: 96, gap: 8 }))
  assert.deepEqual(s, { a: 500 - 152, b: 500 - 48, c: 500 + 56 })
})
