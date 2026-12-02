# Launcher plan

Two launchers share one trigger. Meta+Space and the ACCESS elbow call
`Overlays.setLauncher`, and the selected style answers it.

- **Classic** (`shell/modules/Launcher.qml`): the original, kept as the default
  (`launcher.style: "classic"`). Its content is a modern search list.
- **LCARS** (`shell/modules/LcarsLauncher.qml`): a second design. It uses the LCARS
  language (segmented blocks, header caps, coded labels, colour roles from
  DesignConventions.md) for the content area.

## Selection rules

- Both windows are always created. Each one's `open` is gated on
  `Config.launcherStyle`, so only the selected one shows and requests the chrome.
  Chrome ids stay `"launcher"` for both, so the displacement rules are unchanged.
- The style is changed from the DISPLAY page (LAUNCHER STYLE). The config overlay
  takes the chrome, which closes any open launcher, so the two never overlap.

## Stages

1. Config wiring (done): `launcher.style` key, DISPLAY choice, FONTS section for the
   size tokens. LcarsLauncher.qml is an exact copy of Launcher.qml, with only the
   `open` gate changed to `"lcars"`.
2. Design the LCARS content area with the user (palette roles, header, list rows,
   search field). Confirm against DesignConventions.md before building.
3. Build the list: reuse `Apps.search` and `Apps.launch`; keyboard keys as in Classic
   (type to filter, Up/Down, PageUp/PageDown, Enter to launch, Escape to close).
4. Check both styles against the chrome-swap animations and the rails at 1× and
   other `uiScale` values.

## Open items

- LCARS uses the same WlrLayershell namespace (`lcars-launcher`) as Classic. Give it
  a distinct one if the compositor needs to tell them apart.
- The LCARS file still carries Classic's header comments. Trim or rewrite them when
  the LCARS design lands.
