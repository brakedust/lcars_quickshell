# S6 — Live reload through the config symlink

**Question:** If `~/.config/quickshell/lcars-spike` is a symlink into the
repo, does `qs -c lcars-spike` still live-reload when files are edited?

## How we tested

```sh
ln -sfn "$PWD/spikes/06-reload-symlink/shell" ~/.config/quickshell/lcars-spike
qs -c lcars-spike -vv
```

Then changed `VERSION n` in `shell/shell.qml` repeatedly and watched the
instance's detailed log (`/run/user/1000/quickshell/by-id/<id>/log.log`) for
`Reloading configuration...` and the `console.info` line from
`Component.onCompleted`. Two write styles:

- **in-place** (same inode — what VS Code does),
- **replace-by-rename** (`sed -i`, vim's default, many editors).

## Results

- ✅ **Reload works through the symlink.** Quickshell resolves
  `qs:@/qs/shell.qml` → `file:///home/brad/.config/quickshell/lcars-spike/shell.qml`
  and watches it; in a clean run 4/4 in-place and 4/4 rename edits each
  reloaded ~0.5 s after the save.
- ⚠️ Early attempts looked flaky (missed reloads). That run had several
  `qs` instances started/stopped in a row and I was reading one instance's
  log while editing; a clean single instance was reliable. Use
  `qs list --all` to make sure only one instance runs during dev.
- ℹ️ **`console.log` is hidden by default** — it's Qt's *debug* level and
  Quickshell shows INFO and above. Use `console.info`/`console.warn`, or run
  with `-vv`.
- ℹ️ The terminal output of `qs` didn't show the reload lines in our capture;
  the detailed log file (path printed at startup) and `qs log -c <name>` do.
- ℹ️ `qs list --all` shows PID, config path and Wayland display — handy for
  `status-lcars_shell.sh`.
- ℹ️ Quickshell enables QML language-server tooling only if a `.qmlls.ini`
  exists in the config dir (log: "qmlls.ini is missing"). Creating an empty
  one gives editor completion — add it to `.gitignore`.

## Decision

Keep the named-config symlink (`~/.config/quickshell/lcars` → `<repo>/shell`)
for both dev and the systemd unit. Log with `console.info`. Add an empty
`.qmlls.ini` in `shell/` for editor tooling.
