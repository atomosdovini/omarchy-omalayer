# Changelog

## 0.1.3 (2026-12-25)

- Live reload is bounded: at most one reader per note (changes during a read coalesce into one more read), at most four at once, each under a 3 s deadline; the full scan runs under a 20 s deadline. Output is used only when the run finished (it ends with a completion marker), so a run cut short never replaces a note.
- `omalayer-scan` opens each file once and checks the open descriptor (regular file, size, same inode as the path), so a symlink, FIFO or device swapped in after the listing is never read.

## 0.1.2 (2026-12-25)

- Note files are read with hard limits: only regular files (never a symlink, FIFO or device), at most 256 KiB per note, at most 2000 notes / 32 MiB and 500 deleted notes / 8 MiB, newest first. A huge or linked file can no longer exhaust the shell's memory. Reading moved to `bin/omalayer-scan`; the live-reload watcher and the CLI use the same rules.
- Projects remembered by an older version as raw lookup text (for example `5\tsublime_text`) are dropped on load; only absolute folders are kept.
- Website with an interactive demo, Portuguese README, bilingual store description.

## 0.1.1

- Smooth dragging and folding: the notes of a screen now share one layer that never moves or resizes, so a note no longer jumps while you drag it or open it from its tab. Dropping a note glides it onto the edge it snaps to.
- The note you are typing in gets its own layer, so it always takes the keyboard, and the others never take focus when they appear.

## 0.1.0 (2026-12-24)

First release.

- Notes that belong somewhere: everywhere, a workspace, an app, or a git project (detected from the focused terminal and remembered per workspace). New notes pick the right one; `Ctrl + .` or the chip moves them.
- `SUPER + N` new note, `SUPER + ALT + N` fold or show the notes here, `SUPER + ALT + O` overview. Keys are bound at runtime and only if free.
- Magnetic edge tabs: `Esc` folds a note into a tab on the nearest edge; hover for the title and checklist progress, click to unfold. Notes snap to edges when dragged.
- Three modes per note: float above windows, pinned behind them on the desktop, or a real Hyprland window.
- Safe Markdown: headings, emphasis, links, quotes, lists, clickable checklists, fenced code with highlighting and one-click copy. Smart paste puts pasted code in its own block.
- Overview with search, grouped by context, jump to a note's workspace, and *Recently deleted* (30 days).
- Ink look that follows the Omarchy theme, and a Paper look.
- Notes are plain Markdown files in `~/.local/share/omalayer/notes/`, saved continuously and atomically; outside edits apply live; conflicting edits are kept as a separate note.
- `omalayer` CLI: new (args or stdin), list, get, search, rm, capture, export, import, overview, toggle, reload.
- Multi-monitor aware, including Omarchy's per-monitor workspace numbering; notes hide over fullscreen windows.
