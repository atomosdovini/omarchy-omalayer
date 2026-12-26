<p align="center"><img src="docs/media/logo.png" width="96" alt="OmaLayer logo"></p>

<h1 align="center">OmaLayer</h1>

<p align="center"><b>Your thoughts, right where you need them.</b><br>
Contextual sticky notes for <a href="https://omarchy.org">Omarchy</a>. A note belongs to a workspace, an app or a git project, and it shows up when you get there.</p>

<p align="center"><a href="https://atomosdovini.github.io/omarchy-omalayer/"><b>Website and interactive demo</b></a> · <a href="README.pt-BR.md">Leia em português</a></p>

<p align="center"><img src="docs/media/demo.gif" alt="SUPER+N opens a note tied to the repo, pasted code becomes a code block, Esc folds it into an edge tab, switching workspaces swaps the notes, SUPER+ALT+O searches them all"></p>

```sh
omarchy plugin add https://github.com/atomosdovini/omarchy-omalayer --enable
```

Press `SUPER + N` and start typing.

Needs Omarchy 4.6 or later. No extra packages: it uses tools Omarchy already ships (`jq`, `wl-clipboard`, `git`, `xdg-open`, `notify-send`).

## Why another notes plugin

Most sticky notes are a pile: every note, on every screen, all the time. OmaLayer adds the one thing they miss, **where a note belongs**:

| A note can live… | It shows up… |
|---|---|
| **everywhere** | on every workspace |
| on **a workspace** | only on that workspace, on whichever monitor shows it |
| with **an app** | while that app is focused (a Firefox note, a Slack note) |
| in **a git project** | on the workspace whose terminal is in that repo, even after you alt-tab to the browser or the editor |

You never set this up. A new note goes to the git project if the terminal you're in is inside a repo, and to the current workspace otherwise. Click the chip at the top of a note (or press `Ctrl + .`) to move it: everywhere → workspace → app → project.

## What you get

- **Instant capture.** `SUPER + N` opens a note right where you are, already focused. Close it empty and it's gone: no clutter.
- **Magnetic edge tabs.** `Esc` folds a note into a small tab on the nearest screen edge. Hover it to see the title (and checklist progress), click it to unfold. Dragged notes snap to the edges.
- **Three ways to sit** (the `⋯` menu): *Float* above your windows (the default), *Behind* on the desktop under your windows, or *Window*, a real Hyprland window that tiles, moves between workspaces and shows up in alt-tab.
- **Markdown that stays out of the way.** Headings, bold and italics, links, quotes and lists. `- [ ]` checklists you tick with a click (or `Ctrl + Enter`). Fenced code blocks with light highlighting and a one-click **copy**.
- **Smart paste.** Paste code into a note and it lands in its own code block. `Ctrl + Shift + V` pastes it as is.
- **The overview.** `SUPER + ALT + O` shows every note, grouped by where it lives, with instant search. Enter jumps to a note's workspace and opens it. Deleted notes stay in *Recently deleted* for 30 days.
- **Two looks.** *Ink*, which follows your Omarchy theme's colours and font, and *Paper*, classic pastel sticky notes.
- **A bar widget.** It shows how many notes are in this context. Click for the overview, middle-click for a new note, right-click to show or fold the notes.

<p align="center">
<img src="docs/media/shot-note.png" width="49%" alt="A note tied to the acme-api repo, with a checklist and a code block">
<img src="docs/media/shot-ws2.png" width="49%" alt="Workspace notes on another workspace">
</p>
<p align="center">
<img src="docs/media/shot-overview.png" width="49%" alt="The overview, searching every note">
<img src="docs/media/shot-paper.png" width="49%" alt="The paper look">
</p>

## Shortcuts

| Keys | What it does |
|---|---|
| `SUPER + N` | New note here |
| `SUPER + ALT + N` | Fold every note here into tabs, or bring them all back (notes pinned *behind* come forward until you're done) |
| `SUPER + ALT + O` | Overview and search |
| `Esc` | Stop editing and fold the note into its tab |
| `Ctrl + .` | Move the note to another context |
| `Ctrl + Enter` | Tick or untick the checklist item under the cursor |
| `Ctrl + Shift + Backspace` | Delete the note (it goes to *Recently deleted*) |

OmaLayer binds its keys while it runs, and only keys that are free. If one of them is already yours, it leaves it alone and logs which one. It never edits your Hyprland config. To change or turn off the keys, see [Settings](#settings).

## Your notes are plain files

Each note is a Markdown file in `~/.local/share/omalayer/notes/` (regular files of up to 256 KiB; symlinks are ignored), with a short header for where it lives and where it sits on screen. Edit one in your editor and the note on screen updates. Back them up, sync them or grep them however you like. Nothing leaves your machine, and there are no accounts, no cloud and no telemetry.

Saving is continuous: at most the last quarter second of typing is at risk on a crash. Files are written atomically. If a note changes on disk while you're typing in it, your version wins and the other one is kept as a separate *conflict* note, so nothing is lost.

## Command line

The plugin ships a small CLI, handy for scripts and coding agents:

```sh
ln -s ~/.config/omarchy/plugins/io.github.atomosdovini.omalayer/bin/omalayer ~/.local/bin/omalayer
```

```sh
omalayer new "Deploy after the 3pm freeze"        # a note in this repo (or everywhere outside one)
make test 2>&1 | tail -20 | omalayer new -         # from stdin
omalayer new --workspace 2 "Call the bank"
omalayer new --app firefox "Review the PR queue"
omalayer list                                      # id, where it lives, title
omalayer search freeze
omalayer get <id>
omalayer rm <id>                                   # to the trash, kept 30 days
omalayer capture clipboard                         # or: selection
omalayer export ~/notes-backup                     # plain Markdown out
omalayer import ~/old-notes                        # and in
omalayer reload                                    # re-read notes and settings
```

`omalayer help` lists everything. Notes written from the CLI show up on screen at once, but never take your keyboard focus.

## Settings

Optional. Create `~/.config/omalayer/settings.json` with any of these, then run `omalayer reload`:

```json
{
  "look": "paper",
  "shortcuts": true,
  "keys": { "new": "SUPER + N", "toggle": "SUPER + ALT + N", "overview": "SUPER + ALT + O" },
  "fontSize": 13,
  "hideWhenFullscreen": true,
  "snap": 24
}
```

`look` is `ink` (follows your theme) or `paper`. Set `shortcuts` to `false` to bind no keys at all: the bar widget and the CLI still work.

## How context is detected

Everything comes from events Hyprland already sends: workspace changes, the focused window and window titles. There's no polling and no screen reading.

- **Workspace and app** come straight from Hyprland. On Omarchy's multi-monitor setup each monitor numbers its own workspaces, and notes follow the same numbering as the bar.
- **Git project** comes from the folder the focused terminal is in (through Omarchy's own `omarchy-cmd-terminal-cwd`, which reads `/proc`). It works with the terminals Omarchy ships (Alacritty, Ghostty, Kitty) and other common ones. Editors and browsers aren't asked: each workspace remembers the last repo its terminal was in.

## Honest notes

- Wayland doesn't let one app read another app's text selection directly. "Selected text" capture uses the primary selection (what you last highlighted), which most apps support.
- A note in *Window* mode is an ordinary window, so Hyprland decides where it goes. After a restart it reopens on the current workspace.
- Screenshots and reminders as note types are planned for a later version.

## Remove

```sh
omarchy plugin remove io.github.atomosdovini.omalayer
```

Your notes stay in `~/.local/share/omalayer/`. To remove everything, also delete `~/.config/omalayer/` (settings), `~/.local/state/omalayer/` (remembered projects) and the `~/.local/bin/omalayer` link if you made one.

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). The logic lives in small plain-JS files under `engine/` with tests (`node tests/run.mjs`), and the QML under `core/` and `ui/` only wires it to the screen.

## License

[MIT](LICENSE)
