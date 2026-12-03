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
- [x] **Integrate Bluetooth state/service** — added `BluetoothDevices.qml` over the native `Bluetooth` singleton; runtime probe confirmed the adapter and reactive device model become available after BlueZ initialization.
- [x] **Build the device bay and pairing flow** — added the Bluetooth glyph, hover-open framed device bay, colored paired-device pills, AirPods battery/profile details when available, explicit connect/disconnect, and a discovery/pairing subpanel.
- [x] **Add audio-tool actions** — BudsLink and JamesDSP launch actions resolve installed desktop entries only and use `Apps.launch()`.
- [x] **Integrate into the primary top panel** — added the applet to `Frame.qml` through the existing `Applet` pattern, primary screen only.
- [x] **Fix pairing bay layout** — the device bay and pairing subpanel now size from explicit row heights, so the popup grows and shrinks cleanly when the PAIR NEW DEVICE / CLOSE PAIRING BAY toggle is used. Verified open and closed states with a temporary probe (removed afterwards).
- [x] **Convert to an icon applet** — the applet is now an `IconApplet` (`lcars/IconApplet.qml`): a QML-drawn Bluetooth glyph (`lcars/BluetoothGlyph.qml`) on the panel, with the device bay in a popup anchored to it, opened on hover or click and closed when the pointer leaves. When the rail reveals the applet on a hidden panel (`Frame.qml`, `revealed`), the panel opens in place of the icon. Loads with no binding-loop warnings. Confirmed on screen: the panel opens on mouse over. Rail reveal on hover mode not yet confirmed.
- [~] **Validate behavior (in progress)** — a temporary Quickshell probe loaded the integrated `Frame` and Bluetooth/PipeWire QML without Bluetooth applet errors, and the pairing toggle layout was checked in both directions. Actual connect/disconnect/pair interactions and hardware-dependent profile/app availability remain untested to avoid changing paired-device state.

## Checklist workflow

Once implementation is explicitly authorized, use this checklist to choose the next increment: select the first unchecked item whose prerequisites are complete. Mark it in progress before starting, then update it immediately after its completion checks pass. Record blockers or agreed scope changes here; do not skip unchecked work or add out-of-scope work without confirming with the user.

## Notes and boundaries

- The repository did not previously use Bluetooth, but the installed Quickshell package provides the native module. Other machines still require BlueZ and a Bluetooth adapter; verify these prerequisites if the shell is run outside this Fedora KDE environment.
- The shell already provides applet infrastructure and an `Apps.launch()` path. Its existing `cascade` setting is a whole-panel transition, so the pairing flow should use a compact anchored subpanel rather than changing the shell-wide overlay behavior.
- Keep the panel interaction explicit: connecting, disconnecting, and pairing require clicks, not hover.
- Existing modified project files are outside this plan's edit scope.
