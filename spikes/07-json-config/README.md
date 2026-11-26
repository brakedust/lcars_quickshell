# S7 — `FileView` + `JsonAdapter`: live config, separate state file

**Question:** Can Quickshell 0.2.1 load a user-edited JSON config into typed
QML properties, react live when the file is edited outside the shell, and
write shell-owned state to a *separate* file?

## How we tested

`shell/shell.qml` has two `FileView`s (from `Quickshell.Io`):

- **config** — `data/config.json`, `watchChanges: true`,
  `onFileChanged: reload()`, with a `JsonAdapter` declaring
  `uiScale`, `primaryScreen` and a nested `JsonObject wallpaper { mode,
  intervalMin }`. Never written by the shell.
- **state** — `data/state.json`, `blockLoading: true`,
  `onAdapterUpdated: writeAdapter()`, with a `JsonAdapter` declaring
  `autohide`, `frameMode`. A `Timer` sets both after 1.5 s.

```sh
qs -p spikes/07-json-config/shell -v
# then edit data/config.json from outside (python json.dump)
```

## Results

- ✅ **Typed load:** values (incl. the nested `wallpaper` object) populate
  the adapter's properties on start.
- ✅ **Live external edits:** changing `uiScale` 1.5 → 2.0 on disk fired
  `onUiScaleChanged` within ~2 s; unchanged properties don't fire.
- ✅ **State write:** setting `state.autohide`/`frameMode` produced
  `data/state.json` = `{"autohide": true, "frameMode": "rails"}` (created if
  missing, pretty-printed).
- ✅ **Invalid JSON is safe:** `WARN … JsonAdapter … Failed to deserialize
  json: unterminated object`; previous values kept; shell keeps running.
- ℹ️ `onLoaded` fires on every (re)load, including the failed parse — don't
  treat it as "config valid".
- ℹ️ Paths: `Quickshell.shellDir` gives the config directory; for the real
  shell use `Quickshell.env("HOME")` / XDG dirs for `~/.config/lcars` and
  `~/.local/state/lcars`.
- ⚠️ Harness lesson: don't launch `qs` in the same parallel batch that
  creates its files (first attempt raced and failed with "Could not open
  config file").

## Decision

Use `FileView` + `JsonAdapter` for both files:
`~/.config/lcars/config.json` (user-owned, watched, read-only to the shell)
and `~/.local/state/lcars/state.json` (shell-owned, `writeAdapter()` on
change). Defaults live in the adapter property declarations, so a missing
key just keeps the default.
