# Launch posts

Attach `docs/media/demo.mp4` (or the GIF) to each post. Every claim below matches what the plugin does today.

## Reddit: r/omarchy (also r/hyprland)

**Title:** OmaLayer: sticky notes that know which workspace, app or git repo you're in

I kept losing notes in a pile of stickies that were all on screen all the time, so I built OmaLayer for Omarchy.

Notes belong somewhere: everywhere, one workspace, one app, or a git project. Switch workspaces and the notes change with you. Press `SUPER + N` in a terminal inside a repo and the note belongs to that repo. It stays visible on that workspace while you alt-tab to the browser or the editor.

- `Esc` folds a note into a small magnetic tab on the screen edge
- paste code and it becomes a code block with a copy button; checklists tick with a click
- `SUPER + ALT + O` opens an overview with search, plus recently deleted notes
- each note can float above your windows, sit behind them on the desktop, or become a real tiled window
- notes are plain Markdown files in `~/.local/share/omalayer`, with no cloud and no accounts
- a small CLI (`omalayer new "..."`, `make test | omalayer new -`) for scripts and coding agents

Install: `omarchy plugin add https://github.com/atomosdovini/omarchy-omalayer --enable`

It binds its keys only if they're free and never touches your Hyprland config. Feedback very welcome, especially from multi-monitor setups.

## X / Bluesky / Mastodon

Sticky notes that know where you are, for Omarchy.

A note can belong to a workspace, an app or a git repo, and switching workspaces swaps the notes. Esc folds one into a magnetic edge tab. Notes are plain Markdown files.

omarchy plugin add https://github.com/atomosdovini/omarchy-omalayer --enable

## Omarchy Discord / community

Made a notes plugin with one twist: notes are contextual. A note lives on a workspace, with an app, or in a git project (picked up from your terminal's folder), and it shows up when you get there. `SUPER + N` to write, `Esc` to fold it into an edge tab, `SUPER + ALT + O` for the overview. Notes are plain Markdown and stay local. Repo + 20 s demo: https://github.com/atomosdovini/omarchy-omalayer
