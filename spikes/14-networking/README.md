# S14 — Network data for the NET readout

**Question:** Can `Quickshell.Networking` (new in 0.2.x) drive the NET
readout (connection name/type/state + DN/UP rates), or do we need `nmcli` /
`/proc/net/dev`?

## How we tested

1. Read `/usr/lib64/qt6/qml/Quickshell/Networking/quickshell-network.qmltypes`.
2. `shell/shell.qml` logs `Networking.backend`, `wifiEnabled` and every entry
   of `Networking.devices`, and separately samples `/proc/net/dev` once per
   second with a `FileView` to compute rates.

```sh
timeout 7 qs -p spikes/14-networking/shell
nmcli -t -f DEVICE,TYPE,STATE device     # ground truth
```

## Results

- **API (0.2.1):** `Networking` { `backend`, `devices`, `wifiEnabled`,
  `wifiHardwareEnabled` }, `NetworkDevice` { `name`, `type`, `state`,
  `nmState`, `connected`, `address`, `autoconnect`, `disconnect()` },
  `WifiDevice` { `mode`, `networks`, `scannerEnabled` }, `WifiNetwork`
  { `signalStrength`, `security`, `known`, `connect()`, `forget()` }.
  **No byte counters / rates.**
- ⚠️ **Wired device not listed.** `backend` = 1 (NetworkManager) but
  `Networking.devices` stayed empty after 3 s while `nmcli` reported
  `enp4s0:ethernet:connected`. In 0.2.1 the module appears Wi-Fi-centric.
- ✅ **Rates from `/proc/net/dev` work:** `FileView` + `reload()` each second,
  diff of rx/tx bytes → `enp4s0 DN 0.5 KiB/s | UP 0.2 KiB/s`.
- ℹ️ `FileView.text()` on `/proc` files works after `reload()` (procfs files
  have no size, so they must be re-read, not watched).

## Decision

NET readout: rates from `/proc/net/dev` (`FileView`, 1 s), primary interface
= the one carrying the default route (`/proc/net/route`), state/name from
`nmcli -t` via `Process` on change (or `/sys/class/net/<if>/operstate`).
Revisit `Quickshell.Networking` for Wi-Fi (SSID, signal) if/when needed.
