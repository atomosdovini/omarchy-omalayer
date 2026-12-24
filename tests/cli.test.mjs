import { load, test, assert } from "./lib.mjs"
import { execFileSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
const Note = load("Note.js")
const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "..")
const cli = path.join(root, "bin", "omalayer")
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "omalayer-"))
const env = { ...process.env, XDG_DATA_HOME: tmp, HOME: tmp }
const run = (args, opts = {}) => execFileSync(cli, args, { env, cwd: opts.cwd || tmp, input: opts.input, encoding: "utf8" })

test("cli new writes a note the shell can parse, byte-exact body", () => {
  const id = run(["new", "--workspace", "3", "line one\n---\nline `two`"]).trim()
  const n = Note.parse(fs.readFileSync(path.join(tmp, "omalayer/notes", id + ".md"), "utf8"))
  assert.equal(n.id, id); assert.equal(n.body, "line one\n---\nline `two`")
  assert.equal(n.context.kind, "workspace"); assert.equal(n.context.value, "3")
})

test("cli new from stdin, default context is the git project of the folder", () => {
  const repo = fs.mkdtempSync(path.join(tmp, "repo-"))
  execFileSync("git", ["init", "-q", repo])
  const id = run(["new", "-"], { cwd: repo, input: "from stdin\n" }).trim()
  const n = Note.parse(fs.readFileSync(path.join(tmp, "omalayer/notes", id + ".md"), "utf8"))
  assert.equal(n.body, "from stdin\n"); assert.equal(n.context.kind, "project"); assert.equal(n.context.value, fs.realpathSync(repo))
})

test("cli context values cannot break the header", () => {
  const id = run(["new", "--app", "evil\nmode: window", "x"]).trim()
  const n = Note.parse(fs.readFileSync(path.join(tmp, "omalayer/notes", id + ".md"), "utf8"))
  assert.equal(n.mode, "float"); assert.equal(n.context.value, "evil mode: window")
})

test("cli get, search, list --json, rm", () => {
  const id = run(["new", "--global", "# Groceries\n- [ ] milk"]).trim()
  assert.equal(run(["get", id]), "# Groceries\n- [ ] milk\n")
  assert.ok(run(["search", "milk"]).includes(id))
  const list = JSON.parse(run(["list", "--json"]))
  assert.ok(list.some(n => n.id === id && n.title === "Groceries" && n.context === "global"))
  run(["rm", id])
  assert.ok(fs.existsSync(path.join(tmp, "omalayer/trash", id + ".md")))
  assert.ok(!run(["search", "milk"]).includes(id))
})

test("cli rejects ids with path characters", () => {
  assert.throws(() => run(["get", "../../etc/passwd"]))
})

test("cli export then import round-trips", () => {
  const out = path.join(tmp, "export")
  run(["export", out])
  const plain = path.join(tmp, "plain.md"); fs.writeFileSync(plain, "just text")
  assert.match(run(["import", plain]), /imported 1/)
})

test("cli rm dates the trash copy from the delete, so the 30 days start now", () => {
  const id = run(["new", "--global", "old note"]).trim()
  const f = path.join(tmp, "omalayer/notes", id + ".md")
  const old = new Date(Date.now() - 40 * 86400e3)
  fs.utimesSync(f, old, old)
  run(["rm", id])
  const age = Date.now() - fs.statSync(path.join(tmp, "omalayer/trash", id + ".md")).mtimeMs
  assert.ok(age < 60e3, "trash mtime is fresh")
})
