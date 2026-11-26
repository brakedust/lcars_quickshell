# S9 — `QMLTermWidget` inside Quickshell

**Question:** Does the Fedora `qmltermwidget` package (terminal engine of
cool-retro-term) load and work inside a Quickshell config, so the drop-down
terminal can be drawn entirely in our QML scene?

## How we tested

```sh
sudo -A dnf install qmltermwidget     # 0.2.0^20260531git8913504-2.fc45
```

The package ships no `.qmltypes`, so the API came from
`strings /usr/lib64/qt6/qml/QMLTermWidget/libqmltermwidget.so`.
`shell/shell.qml` puts a `QMLTermWidget` + `QMLTermSession` in a layer-shell
`PanelWindow` (layer `Overlay`, `keyboardFocus: OnDemand`), starts the shell,
then `sendText`s a command and samples session properties while `sleep 3`
runs.

## Results

- ✅ `import QMLTermWidget` (no version) works; renders a real terminal
  (bash prompt + colours) inside a Quickshell layer surface.
- ✅ `QMLTermSession`: `startShellProgram()` starts `$SHELL` (`/bin/bash`) in
  `initialWorkingDirectory`; `sendText()` types into it; `tput` reported a
  correct 98×20 grid for 900×420 px at 11 pt DejaVu Sans Mono.
- ✅ **Tab-label data available:** `title` (`brad@brad-desktop:~`, with
  `titleChanged`), `foregroundProcessName` (`sleep` while it ran),
  `hasActiveProcess`, `currentDir`.
- ✅ Color schemes: `availableColorSchemes` lists 14 bundled (`WhiteOnBlack`,
  `cool-retro-term`, `Solarized`, …). An LCARS scheme = a `.colorscheme`
  file (Konsole format) — location for custom schemes to check when we build.
- API names seen: `QMLTermWidget` { `session`, `colorScheme`,
  `availableColorSchemes`, `font`, `kbScheme`, `lineSpacing`,
  `blinkingCursor`, `fullCursorHeight`, `terminalUsesMouse`,
  `copyClipboard()`, `pasteClipboard()` }, `QMLTermSession` {
  `shellProgram`, `setShellProgram()`, `setArgs()`,
  `initialWorkingDirectory`, `startShellProgram()`, `sendText()`,
  `sendKey()`, `title`, `foregroundProcessName`, `currentDir`,
  `hasActiveProcess`, `finished` }; plus `QMLTermScrollbar` (QML).
- ✅ **Typing by hand works** (Brad clicked the panel and typed): with
  `keyboardFocus: OnDemand`, clicking the layer surface gives it keyboard
  focus on KWin.

## Decision

Build the drop-down terminal on `QMLTermWidget`. Tab label =
`foregroundProcessName` when `hasActiveProcess`, else the shell name.
Add `qmltermwidget` to the installer's dependency check.
