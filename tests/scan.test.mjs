import { load, test, assert } from "./lib.mjs"
import { execFileSync, spawnSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
const Note = load("Note.js")
const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "..")
const scanner = path.join(root, "bin", "omalayer-scan")

function vault() {
  const d = fs.mkdtempSync(path.join(os.tmpdir(), "omalayer-scan-"))
  fs.mkdirSync(path.join(d, "notes")); fs.mkdirSync(path.join(d, "trash"))
  return d
}
function note(dir, id, body = "hi") {
  const n = Note.create({ body }, Date.now()); n.id = id
  fs.writeFileSync(path.join(dir, id + ".md"), Note.serialize(n))
}
function scan(d, env = {}) {
  const out = execFileSync(scanner, [path.join(d, "notes"), path.join(d, "trash")], { env: { ...process.env, ...env }, encoding: "utf8" })
  return out.split("\x1e").filter(Boolean).map(c => c.slice(c.lastIndexOf("/", c.indexOf("\x1f")) + 1, c.indexOf("\x1f")))
}

test("scan reads notes and deleted notes", () => {
  const d = vault(); note(path.join(d, "notes"), "a1"); note(path.join(d, "trash"), "t1")
  assert.deepEqual(scan(d).sort(), ["a1", "t1"])
})

test("scan never follows a symlinked note", () => {
  const d = vault(); note(path.join(d, "notes"), "a1")
  const outside = path.join(d, "secret.md"); note(d, "secret")
  fs.symlinkSync(outside, path.join(d, "notes", "linked.md"))
  fs.symlinkSync("/dev/zero", path.join(d, "notes", "zero.md"))
  assert.deepEqual(scan(d), ["a1"])
})

test("scan skips a note over the size limit", () => {
  const d = vault(); note(path.join(d, "notes"), "small")
  note(path.join(d, "notes"), "big", "x".repeat(5000))
  assert.deepEqual(scan(d, { OMALAYER_MAX_NOTE_BYTES: "2000" }), ["small"])
})

test("scan stops at the note count and the total byte budget, newest first", () => {
  const d = vault(), n = path.join(d, "notes")
  for (let i = 0; i < 6; i++) { note(n, "n" + i); fs.utimesSync(path.join(n, "n" + i + ".md"), 1000 + i, 1000 + i) }
  assert.deepEqual(scan(d, { OMALAYER_MAX_NOTES: "3" }), ["n5", "n4", "n3"])
  const size = fs.statSync(path.join(n, "n0.md")).size
  assert.deepEqual(scan(d, { OMALAYER_NOTES_BUDGET: String(size * 2) }), ["n5", "n4"])
})

test("scan --one reads one regular file and refuses links and big files", () => {
  const d = vault(), n = path.join(d, "notes"); note(n, "a1"); note(n, "big", "x".repeat(5000))
  fs.symlinkSync("/dev/zero", path.join(n, "zero.md"))
  const one = (f, env = {}) => spawnSync(scanner, ["--one", path.join(n, f)], { env: { ...process.env, ...env }, encoding: "utf8", timeout: 5000 })
  assert.equal(Note.parse(one("a1.md").stdout).id, "a1")
  assert.equal(one("zero.md").status, 1)
  assert.equal(one("big.md", { OMALAYER_MAX_NOTE_BYTES: "2000" }).status, 1)
})

test("scan output counts only when it ends with the completion marker", () => {
  const d = vault(); note(path.join(d, "notes"), "a1")
  const out = execFileSync(scanner, [path.join(d, "notes"), path.join(d, "trash")], { encoding: "utf8" })
  assert.equal(out.endsWith("\x1d"), true)
  assert.equal(Note.complete(out), out.slice(0, -1))
  assert.equal(Note.complete(out.slice(0, -5)), null)
  assert.equal(Note.complete(""), null)
})

test("scan --one never blocks on a FIFO", () => {
  const d = vault(), f = path.join(d, "notes", "pipe.md")
  execFileSync("mkfifo", [f])
  const r = spawnSync(scanner, ["--one", f], { encoding: "utf8", timeout: 3000 })
  assert.equal(r.status, 1)
})

test("reader queue: one read per note, a capped number at once, changes coalesce", () => {
  const q = Note.readQueue(2)
  assert.equal(q.request("a"), true)       // start
  assert.equal(q.request("a"), false)      // running: remembered, not started
  assert.equal(q.request("a"), false)      // still one re-read, not two
  assert.equal(q.request("b"), true)
  assert.equal(q.request("c"), false)      // cap reached: waits
  assert.equal(q.request("c"), false)      // queued once
  assert.equal(q.finished("a"), "a")       // a changed while read: read it again first
  assert.equal(q.finished("a"), "c")       // then the waiting one
  assert.equal(q.finished("b"), "")
  assert.equal(q.finished("c"), "")
  assert.equal(q.request("c"), true)
})
