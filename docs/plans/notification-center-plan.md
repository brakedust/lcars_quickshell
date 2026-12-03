# LCARS notification center plan

## Goal

Extend the existing Freedesktop notification server and popup cards with a
reviewable in-session history, Do Not Disturb (DND), and an icon-only notification
applet. Preserve the current notification appearance and add a selectable
pill-based style that fits the LCARS language.

Implementation is complete; the last end-to-end checklist item records the
remaining manual verification.

## Confirmed scope and behavior

- Reuse `services/Notifications.qml` and `modules/NotificationPopups.qml`; do not
  add a second notification server or system dependency.
- Group all icon-only applets in the primary top bar immediately before the
  Session button. This includes moving the existing Bluetooth applet and adding
  the notification applet; keep the group contiguous at the right end of the bar.
  Activating the notification icon opens its history panel, following
  `lcars/IconApplet.qml` and the Bluetooth applet's anchored-panel pattern.
- Retain up to the latest 50 notifications in memory for the current shell
  session. History does not persist across shell restarts.
- DND is session-only and starts off each time the shell starts. While enabled,
  suppress ordinary popup cards but continue recording notifications in history.
  Critical notifications bypass DND.
- Provide text search over app name, summary, and body, plus app-name and urgency
  filters.
- Historical entries are read-only after the sender dismisses them or they expire.
  Keep action buttons only while the original notification remains active and its
  action callbacks are valid.
- The notification center's CLEAR control dismisses active notifications and
  clears all session history; DND remains unchanged. Each history item can copy
  its app name, summary, and body as plain text. Image notifications remain
  unsupported.
- Support two selectable styles in the existing configuration UI. The current
  popup style remains the default; the selected style applies to both live popups
  and the history panel.
- The new style uses a pill-shaped item title, text on a black background, and a
  surrounding hairline, with the Bluetooth device bay as a visual reference.
- Add both static examples for the styles to the component Gallery and a
  user-triggered sample notification that exercises the real notification path.
- Keep the existing plain-text notification capability. Image notifications,
  markup, grouping, and history persistence are outside this plan.

## Implementation checklist

- [x] **Confirm scope and save this plan** — record the history, DND, applet,
  filtering, style, and sample decisions here. No implementation files changed.
- [x] **Add session history and DND state** — capture display-safe snapshots of
  incoming notifications, retain only the latest 50 for this session, and track
  whether each original notification is still active. Add a DND state that starts
  off on shell startup. Ordinary notifications remain in history while DND
  suppresses their popups; critical notifications still produce popups.
  **Check passed:** runtime probes verified expiry and sender close transition
  entries to read-only, the 50-item cap, DND history capture and suppression,
  critical bypass, and session state surviving a soft reload. Temporary test
  hooks and test notifications were removed.
- [x] **Group icon applets and build the history panel** — move the existing
  Bluetooth icon applet and add the notification icon applet as a contiguous
  group at the right end of the primary top bar, immediately before the Session
  button. Open a Bluetooth-inspired history panel from the notification icon.
  Include a DND toggle, a clear-all control, per-entry text copy, text search over
  app name/summary/body, app and urgency filters, and clear empty/no-match states.
  Render history entries with the agreed pill title, black text area, and hairline
  treatment.
  **Check passed:** the live panel opened at the current UI scale, the icon group
  was visible immediately before Session, and matching/no-match history filters
  returned expected results. Earlier service probes verified DND filtering,
  expiry, and critical bypass.
- [x] **Add selectable notification styles** — preserve the existing card style,
  implement the pill-based style, and expose a style setting in the configuration
  UI using the existing JSON-backed settings pattern. Default to the current
  style and apply the selection consistently to popup and history cards.
  **Check passed:** the setting defaults to CLASSIC, both style values were
  switched at runtime, and the pill treatment rendered in live popups and
  history; the classic history treatment also rendered. The original style and
  DND state were restored after testing.
- [~] **Add examples and verify end to end** — show both styles in the component
  Gallery and add a user-triggered sample notification that travels through the
  real notification pipeline. Update `DesignConventions.md` with the icon-applet
  placement rule and notification styles, then update this checklist with the
  final behavior.
  **Check in progress:** both Gallery examples rendered, the normal sample used
  the real notification server and appeared in history/popup, and its popup
  expired while history remained. DND and critical-popup behavior passed the
  earlier service probes. Clear-all and native clipboard text-copy controls are
  implemented; still to verify manually: the Gallery's critical sample button,
  active-action callbacks, clear-all/copy interaction, and layout across
  additional UI scales. Final shell reload and QML log checks passed with no
  temporary test hooks.

## Execution notes

- The user explicitly authorized implementation. The completed increments are
  recorded above; finish the remaining end-to-end checks before marking the last
  item complete.
- Keep notification snapshots separate from live Quickshell `Notification`
  objects so history does not depend on a D-Bus object remaining tracked.
- Avoid replaying sender actions from historical entries; their callbacks may no
  longer be valid after dismissal or expiry.
