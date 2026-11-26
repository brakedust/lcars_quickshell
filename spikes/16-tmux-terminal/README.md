# S16 — tmux inside `QMLTermWidget` (session persistence)

**Question:** If each drop-down terminal tab runs `tmux new-session -A`
inside `QMLTermWidget`, does it render and behave correctly, and do the
shell sessions survive a Quickshell reload (and a full shell exit)?

## How we tested

- `shell/tmux.conf`: `status off`, `mouse on`, `escape-time 0`,
  `default-terminal tmux-256color`, `Tc` override, `set-titles on`
  (`#{pane_current_command} · #{b:pane_current_path}`), `history-limit 20000`.
- `shell/shell.qml`: `QMLTermSession` with
  `setShellProgram("tmux")` +
  `setArgs(["-L","lcars-spike","-f",<conf>,"new-session","-A","-s","s16"])`
  before `startShellProgram()`; `IpcHandler` `s16.type(text)`,
  `s16.setWidth(px)`; a visible `S16 RELOAD n` marker.
- Started a 600 s counter in the tab, then: edited the marker (live reload),
  resized 900 → 600 px via IPC, screenshots, Brad scrolled/typed by hand,
  finally stopped Quickshell entirely and listed tmux sessions.

## Results

- ✅ **Survives reload:** same pane PID (47673) and running command before
  and after; old tmux client went away, the new one (`/dev/pts/5` → `/7`)
  attached automatically; the counter kept counting (`tick 26…43` after the
  reload, see `after-reload-and-resize.png`).
- ✅ **Survives a full Quickshell exit:** session `s16` still listed after
  `qs` was stopped (detached) — reattach on next start.
- ✅ **Colors:** inside tmux `TERM=tmux-256color`, `tput colors` = 256;
  256-color *and* 24-bit truecolor escapes rendered correctly
  (`before-reload.png`). Outer terminal reports `xterm-256color`.
- ✅ **Resize:** 900 → 600 px changed client and pane 98×19 → 64×19.
- ✅ **Mouse wheel scrollback** (Brad): scrolled back past the reload to
  `tick 1` and the color line — tmux history, not the widget's.
- ✅ **Typing/Ctrl+C** (Brad): stopped the counter, `ls` worked.
- ⚠️ **Tab label:** `foregroundProcessName` is now always `tmux: client`
  (the widget only sees the tmux client). Use **`title`** instead — with
  `set-titles on` it reported `bash · brad`, then `sleep · brad`.

## Decision

Confirmed: one Quickshell config, tabs = tmux sessions on a private server
(`-L lcars`), our `tmux.conf`, `new-session -A -s lcars-<n>`. Tab label from
the session `title`. On startup, rebuild tabs from
`tmux -L lcars list-sessions`.
