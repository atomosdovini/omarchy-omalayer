# Contributing to OmaLayer

Thanks for helping. Issues and pull requests are welcome.

## Layout

- `engine/` is plain JavaScript (`.pragma library`) with no Qt in it: the note format, context rules, geometry, the Markdown renderer and settings. All the logic that can be tested lives here.
- `core/` holds the QML services: `Store` (files on disk), `Desk` (Hyprland events → context) and `Shortcuts` (runtime key binds).
- `ui/` holds what you see: note cards, one fixed layer per screen (`NoteLayer`) holding its notes (`NoteItem`), window-mode notes and the overview. Notes move inside a layer that never moves or resizes, which keeps dragging and folding smooth.
- `Service.qml` and `BarWidget.qml` are the plugin's entry points (see `manifest.json`).
- `bin/omalayer` is the CLI and `bin/omalayer-project` the terminal-to-repo lookup.

## Working on it

```sh
node tests/run.mjs          # the engine tests; they must stay green
scripts/dev-sync            # copy the checkout into your plugins folder and restart the shell
journalctl -t omarchy-shell -f | grep -i omalayer
omarchy-shell omalayer status   # JSON: what is placed where, and why
```

Quickshell caches QML types, so changes need a shell restart (`dev-sync` does it).

## Ground rules

- Note text is data. It is never passed to a shell, `hyprctl eval` or a URL handler except `http`, `https` and `mailto` links the user clicks. Anything new that runs a process takes arguments as an array, never a string built from note content.
- Never write to the user's Hyprland or shell config. Key binds happen at runtime and are removed on exit.
- No polling. React to Hyprland events and file changes.
- New logic goes in `engine/` with a test that fails first.
- Keep notes plain Markdown that any editor can open.

## Releases

Bump `version` in `manifest.json`, add a `CHANGELOG.md` entry, tag `vX.Y.Z`.
