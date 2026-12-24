# OmaLayer — design

Date: 2026-12-24 · Environment: Omarchy 4.6.1, Quickshell 0.3.2, Hyprland 0.57.2 (Lua config)

Tagline: **Your thoughts, right where you need them.**

## 1. Intent

A note layer for the Omarchy desktop that knows where you are. Notes belong to a
context (global, workspace, app, git project) and appear by themselves when you
go there. They float over your work, fold into small tabs on the screen edge,
and are one shortcut away. Goal: become the notes plugin people keep installed
in Omarchy, through real usefulness and a recognizable look, not hype.

## 2. Findings that shape the design

- The marketplace catalog (plugins.omarchy.org/catalog.json, 6,182 plugins)
  lists ~45 note/scratchpad plugins. The most starred is Uber Notebook (22★),
  then Field Notes (15★), Omasticky (6★). Omaslots 0★; omarchy-stickynote (GTK)
  is not listed.
- **None ties notes to a workspace, app or project.** `jot` has edge notes but
  no context. Context is the wedge; edge tabs are the second hook.
- The name "OmaLayer" is free (no GitHub repo, no catalog id).
- Plugins cannot declare keybindings in the manifest. The shell itself binds
  through Hyprland global shortcuts (`GlobalShortcut`, appid + name) and
  `hyprctl eval` runs Lua at runtime, so a plugin can add binds for the session
  without touching user files.
- Free on this machine: `SUPER + N`, `SUPER ALT + N`, `SUPER ALT + O`.
- Wayland limits: no global "selected text" API, but `wl-paste --primary`
  reads the primary selection (last highlighted text) on demand. Window
  position of our own surfaces is ours (layer-shell margins). App context is
  available from `Hyprland.activeToplevel` (class). Project context is only
  reliable for terminals: follow the focused window's pid to its child shell's
  cwd and look for a git root.

## 3. Goals

1. Instant note from a shortcut, cursor in the note, no setup.
2. Beautiful floating notes that adapt to the Omarchy theme.
3. Contextual notes: global / workspace / app / project, shown automatically.
4. Collapsible, magnetic edge tabs.
5. Reliable local persistence (Markdown files), recovery of deleted notes.
6. One-command install through `omarchy plugin add`; clean uninstall.
7. A demo that sells the idea in 10 seconds.

## 4. Non-goals (MVP)

Sync, accounts, AI, cloud APIs; reminders with time triggers; screenshot/image
notes (v1.1); browser-tab or editor-file contexts; rich text; collaboration;
encryption.

## 5. Anti-goals (a failure even if it works)

- Stealing keyboard focus when you didn't ask (switching workspace must never
  move focus into a note).
- A note covering your work with no one-key way out.
- Any background polling loop.
- Losing typed text. Target: at most the last ~250 ms of typing on a hard
  crash or power cut, nothing on restart, fold, blur or shutdown.
- Note content able to run commands.
- Writing into the user's Hyprland or shell config files.

## 6. Approaches considered

- **A. Inside the Omarchy shell (chosen).** `service` + `bar-widget` plugin,
  notes are shell surfaces. Native install/update/uninstall, theme for free, no
  extra process. Cost: a shell restart blinks the notes (data is on disk).
- B. Own Quickshell instance: independent, but needs an autostart entry and
  loses native integration — against the zero-friction goal.
- C. Native Qt/GTK app + bar stub: heavier, no automatic theming, harder to
  install (the GTK competitor has 0★).

User handed the technical choice to me; A matches how OmaLife, RiceKit and
Archipelago are built and listed.

## 7. Decisions made with the user

- **Three placement modes per note**, switchable from the note's pin menu:
  1. **Float** (default): layer-shell `Top`, above windows.
  2. **Behind**: layer-shell `Bottom`, on the desktop under windows.
  3. **Window**: a real Hyprland window (Quickshell `FloatingWindow`), tiles,
     moves between workspaces, shows in alt-tab.
- **New-note context**: current workspace by default; if the focused window is
  a terminal inside a git repo, the project. One key in the note cycles
  global → workspace → app → project.
- **Edge tabs follow context** too: switching workspace swaps the visible tabs.

## 8. Product design

### 8.1 Interactions

| Action | Default | Notes |
|---|---|---|
| New note | `SUPER + N` | Opens on the focused monitor near the cursor, focused, empty. |
| Show / fold all notes of this context | `SUPER ALT + N` | Toggles between open notes and edge tabs. |
| Overview | `SUPER ALT + O` | Fullscreen overlay, search, jump, restore. |
| Fold focused note to tab | `Esc` | Focus returns to the previous window. |
| Cycle context | `Ctrl + .` in a note | global → workspace → app → project. |
| Checklist toggle | click `[ ]` or `Ctrl + Enter` on the line | |
| Copy code block | click the copy chip | |
| Delete | `Ctrl + Shift + Backspace` / menu | Goes to trash (30 days). |
| Capture clipboard | `SUPER ALT + V`? (only if free) and CLI | New note with clipboard text. |
| Capture selection | CLI / menu item | `wl-paste --primary`. |

Shortcuts are registered at runtime with `hyprctl eval` binding to
`global omalayer:<name>`, only when the key is unbound, re-applied on
Hyprland's `configreloaded` event, removed when the plugin unloads. Users can
change or disable them in plugin settings; the README shows the `o.bind` line
for permanent custom binds.

### 8.2 Magnetic notes and tabs

- Drag by the header; resize from the bottom-right corner.
- On release within 24 px of a screen edge, the note snaps flush to it (spring
  animation). A note snapped to the left/right edge can fold into a **tab**.
- Folding animates the card shrinking into a ~28×96 px tab on its edge, showing
  the note's color strip and a 2–3 letter glyph (first word / type icon).
  Tabs on the same edge stack with 8 px gaps; hover peeks the title.
- Click a tab or `SUPER ALT + N` to unfold. Unfolded notes not snapped to an
  edge fold to the nearest edge.

### 8.2.1 Behaviour per mode *(builder call)*

| | Float | Behind | Window |
|---|---|---|---|
| Folds to edge tab | yes | no | no (Hyprland owns it) |
| `Esc` | folds | releases focus | nothing special |
| `SUPER ALT + N` | fold/unfold all | **peek**: raises behind notes to the top layer until pressed again or `Esc` | ignored |
| Editing | click | click when visible, or during peek | normal window |

### 8.3 Context

- Context kinds: `global`, `workspace:<name>`, `app:<class>`,
  `project:<git-root>`.
- Visible set = global ∪ current workspace ∪ focused app ∪ current project.
- **Current project is remembered per workspace (decided by the user):** each
  workspace keeps the last git project its terminal was in, and that project's
  notes stay visible on the workspace while you use the browser or editor,
  until a terminal on it enters another repo (or leaves all repos for a
  non-repo folder — then it clears). Persisted across restarts.
  Recomputed on Hyprland events (workspace change, active window change) — no
  polling. Project lookup runs one tiny script per active-window change of a
  terminal class, result cached per pid.
- Notes not in the visible set fade out (160 ms); entering ones fade/slide in.
- A small context chip in each note header shows where it lives
  (`◎ global`, `▣ 3`, `◇ firefox`, `⌥ omarchy-omalayer`).
- **Per monitor** *(builder call)*: each monitor shows the notes of the
  workspace it is displaying, plus global notes on the monitor they were placed
  on. A workspace note's workspace wins over its stored monitor: it is drawn on
  whichever monitor shows that workspace.
- Window-mode notes are left to Hyprland (they live on a workspace); context
  only applies to float/behind. Their frontmatter stores `workspace` and
  geometry; on restart they reopen there through a one-shot window rule.
  *(builder call)*

### 8.4 Note content

One editor: plain Markdown text, lightly rendered when not focused:
headings, bold/italic, links (clickable, http/https/mailto only, opened with
`xdg-open` via argv, never a shell), `- [ ]` checklists (clickable), fenced code
blocks in mono with a copy chip and basic keyword/string/comment highlighting.
When focused, the raw Markdown is edited. Note "type" is inferred, not chosen:
a note that is mostly a code block gets the code style; mostly checklist gets
progress in the tab glyph.

### 8.5 Overview

Fullscreen overlay (layer `Overlay`, keyboard exclusive while open): search
field focused, notes as a masonry of cards grouped by context, recently deleted
row at the end. Enter/click on a note: switch to its workspace (or the project
note's last workspace) and unfold it. `Del` trashes, `R` restores from trash.
Opening animation: cards fly from their on-screen positions into the grid.

### 8.6 Visual identity

**Gate:** the plan stops after the mockups until the user picks. Card and tab
styling is built after the pick; logic (store, context, snapping) can go first.
Ships: Paper + the picked direction (if Paper is picked, plus theme-native).


Implementation starts by showing the user **three visual directions** as
mockups (one page) and they pick. Candidates:
1. **Paper** — warm paper colors, subtle grain, soft shadow, serif-ish title.
2. **Theme-native glass** — Omarchy theme background/foreground/accent, thin
   border in accent, flat, crisp.
3. **Ink strip** — neutral card with a bold colored left strip that becomes the
   folded tab (the strip *is* the signature: card and tab are the same object).

Both a paper look and a theme-native look ship; the chosen direction is the
default. Note colors: a curated set of 6 that is derived from the current
theme's palette for the native look.

### 8.7 First run

On first enable, one welcome note appears on the current workspace explaining
the three shortcuts in three lines, already folded/unfolded once to show the
motion. Deleting it ends onboarding.

## 9. Technical design

### 9.1 Package layout

```
manifest.json          kinds: service, bar-widget; keepLoaded
Service.qml            loads store, contexts, shortcuts, IPC; hosts layers
BarWidget.qml          icon + count of notes in context; click = overview
core/Store.qml         file I/O, index, autosave, trash
core/Context.qml       Hyprland events → visible context set
core/Shortcuts.qml     GlobalShortcut + runtime bind/unbind
engine/*.js            pure logic (frontmatter, markdown, snapping, context)
ui/NoteCard.qml        the card (shared by all modes)
ui/LayerNote.qml       PanelWindow host for float/behind
ui/WindowNote.qml      FloatingWindow host
ui/Tab.qml, ui/Overview.qml
bin/omalayer           CLI
tests/                 JS unit tests (node) for engine/*
```

### 9.2 Storage

- `~/.local/share/omalayer/notes/<id>.md`, trash in `…/trash/`.
- Each file: YAML-ish frontmatter (`id, created, updated, context, mode,
  folded, edge, color, monitor, x, y, w, h`) then the Markdown body.
  Geometry stored as fractions of the monitor plus monitor name.
- Writes are debounced 250 ms and atomic (write temp + fsync + rename),
  flushed immediately on blur, fold, mode change and shell shutdown. A read
  error is never followed by a write (lesson from OmaLife review). *(builder
  call)*
- External edits: each loaded note has its own `FileView watchChanges`, so an
  edit in any editor is picked up live. New files: the CLI touches `…/index`
  (watched); files dropped in by hand appear on the next overview open or
  restart. *(builder call)*
- Conflicts: while a note is being edited in the UI, the UI owns it. If its file
  changes on disk meanwhile, the UI version is saved and the disk version is
  kept as `<id>.conflict-<timestamp>.md`, shown as its own note. When the note
  is not being edited, disk wins and the card reloads. *(builder call)*
- Uninstall leaves notes in place (documented, with the path).

### 9.3 Surfaces

- One `PanelWindow` per visible float/behind note: anchored top-left, size of
  the card, position via margins; `keyboardFocus: OnDemand` only while the note
  is being edited, `None` otherwise — guarantees no focus stealing.
- Tabs: one thin `PanelWindow` strip per monitor edge in use.
- Multi-monitor: notes live on their monitor by name; if it's gone, they appear
  on the focused monitor (not rewritten until moved). Scale handled by
  Quickshell logical coords.
- Locked session: hide all notes (`omarchy-shell lock isLocked`, fail closed).

### 9.4 CLI (`bin/omalayer`)

`omalayer new [--context …] [text|-]`, `list`, `get <id>`, `search <q>`,
`capture clipboard|selection`, `export <dir>`, `import <dir>`, `open|overview`.
Writes Markdown files directly; UI commands go through `omarchy-shell` IPC.
Gives coding agents a plain way to leave and read notes.

### 9.5 Testing

- Node unit tests for engine JS (frontmatter round-trip, context resolution,
  snapping math, markdown rendering escapes, link scheme filter).
- Manual + scripted checks on the real machine: install from a fresh clone via
  `omarchy plugin add`, shortcuts, workspace switching, restart persistence,
  monitor unplug simulation (`hyprctl output` fake outputs), lock screen,
  uninstall leaves the system as before.

## 10. MVP vs later

MVP (v0.1): §8.1–8.7 except screenshot notes and `capture selection` from a
key; CLI; release kit (README, icon/logo, real screenshots, GIF of the 5-step
demo, CHANGELOG, CONTRIBUTING, LICENSE MIT, SUBMISSION-ready manifest, launch
post drafts).
v1.1: screenshot/image notes (`grim` + `slurp`), reminder notes via Omarchy
reminders, VS Code/Zed project detection from window titles.

## 11. Release rules

- Nothing is published (repo, marketplace issue, posts) without the user's
  approval.
- noreply git identity; public material in English.

## 12. Left to the builder

Exact animation curves and durations, the 6-color palette values, tab glyph
rules, icon artwork details, file watcher mechanics, test harness shape.
