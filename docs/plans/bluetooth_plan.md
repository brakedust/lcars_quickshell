# Bluetooth device applet plan

## Goal

Plan a Bluetooth pairing and connection applet for the LCARS Quickshell panel. Saving this checklist does not authorize implementation; wait for the user's separate, explicit instruction before changing applet or service code.

## Integration decision

- Use the installed `Quickshell.Bluetooth` QML module, which wraps BlueZ over the system D-Bus. Do not add a custom daemon, direct D-Bus implementation, or `bluetoothctl` runtime dependency for the initial implementation.
- Confirmed on the target machine: Quickshell 0.2.1 includes the Bluetooth QML module; BlueZ 5.88 is installed, `bluetooth.service` is active, and the adapter is powered and pairable. No additional system component or package is needed on this machine.
- Use the `Bluetooth` singleton and its `defaultAdapter` / `devices` models. Device objects expose paired/connected state, `connect()`, `disconnect()`, `pair()`, `cancelPair()`, and optional `batteryAvailable` / `battery` properties. Start or stop discovery through the adapter's `discovering` property.
- The Bluetooth QML API does not expose an active audio-profile field. If the existing PipeWire API exposes reliable profile metadata for the active headset, show it as optional information; otherwise omit it. No new audio component is planned.
- The Bluetooth operations have no structured QML result or error signal; failures are logged by Quickshell. During implementation, verify how state transitions can provide visible, truthful operation feedback. If they cannot, add only a focused error-result mechanism rather than treating a void call as success.

## Confirmed scope and behavior

- Place the applet on the primary screen's top panel, alongside the existing applets.
- Show a Bluetooth symbol as the compact panel control. Hover opens a device bay; hover itself never changes device state.
- List registered (paired) devices, prioritizing AirPods. Use blue for connected devices and dim slate for disconnected devices.
- Clicking a paired device explicitly connects or disconnects it.
- Include a separate `PAIR NEW DEVICE` action that opens a compact LCARS pairing/discovery subpanel. Do not add a separate subpanel for audio tools.
- Show AirPods battery details when BlueZ reports them; attempt audio-profile details only through reliable metadata from the existing PipeWire API, and omit them when unavailable.
- Add direct launch actions for installed BudsLink and JamesDSP desktop entries only, using the existing `Apps.launch()` path.
- Use the project's LCARS Pills, Buttons, Hairline framing, theme colors, and existing applet conventions.

## Implementation checklist

- [x] **Persist the plan** — saved at `docs/plans/bluetooth_plan.md`; no implementation files changed.
- [x] **Verify Bluetooth integration** — confirmed the installed Quickshell 0.2.1 `Quickshell.Bluetooth` API and BlueZ 5.88 runtime; the service is active and the adapter is powered/pairable. Device pairing, connection and battery APIs are available. Active audio profile and structured QML operation errors are not exposed and remain bounded limitations as described above.
- [ ] **Integrate Bluetooth state/service** — consume the native `Bluetooth` singleton and default adapter/device models for observable adapter, paired/discovered, connection, pairing, and optional battery state. Avoid adding another daemon or shell-command dependency.
- [ ] **Build the device bay and pairing flow** — create the Bluetooth glyph/control, hover-open framed device list, connected/disconnected colors, AirPods details where available, explicit connect/disconnect rows, and the `PAIR NEW DEVICE` discovery/pairing subpanel.
- [ ] **Add audio-tool actions** — expose BudsLink and JamesDSP as direct launch actions only when their desktop entries are installed; launch through `Apps.launch()`.
- [ ] **Integrate into the primary top panel** — add the applet using the existing `Applet` pattern in `Frame.qml`, visible only on the primary screen.
- [ ] **Validate behavior** — run the narrowest available QML checks and a Quickshell runtime check; verify paired-device listing, connect/disconnect, discovery/pairing, state colors, AirPods optional details, app-launch availability, and visible failures for unavailable operations.

## Checklist workflow

Once implementation is explicitly authorized, use this checklist to choose the next increment: select the first unchecked item whose prerequisites are complete. Mark it in progress before starting, then update it immediately after its completion checks pass. Record blockers or agreed scope changes here; do not skip unchecked work or add out-of-scope work without confirming with the user.

## Notes and boundaries

- The repository did not previously use Bluetooth, but the installed Quickshell package provides the native module. Other machines still require BlueZ and a Bluetooth adapter; verify these prerequisites if the shell is run outside this Fedora KDE environment.
- The shell already provides applet infrastructure and an `Apps.launch()` path. Its existing `cascade` setting is a whole-panel transition, so the pairing flow should use a compact anchored subpanel rather than changing the shell-wide overlay behavior.
- Keep the panel interaction explicit: connecting, disconnecting, and pairing require clicks, not hover.
- Existing modified project files are outside this plan's edit scope.
