# Calendar panel plan

## Goal

Add a calendar panel to the LCARS Quickshell frame. Clicking the top-left elbow opens it as a slide-out applet from the top rail. Saving this checklist does not authorize implementation; wait for the user's separate, explicit instruction before changing shell code.

## Confirmed decisions

- **Trigger:** the whole top-left elbow (the stardate/clock area) on the primary screen. The elbow currently has no click handling; `elbowInteractive` is not set on the top edge in [Frame.qml](/home/brad/projects/lcars_quickshell/shell/modules/Frame.qml:278).
- **Presentation:** slides out from the top rail, like the other applets.
- **Content:** a month grid only. No events or external calendar data source.
- **Navigation and dates:** provide previous/next year controls that preserve the displayed month; distinguish weekend day numbers with the coral accent.

## Verified context

- The ACCESS elbow on the bottom edge is the working pattern for a clickable elbow: `elbowInteractive: true` and `onElbowClicked` ([Frame.qml](/home/brad/projects/lcars_quickshell/shell/modules/Frame.qml:410-417)).
- Elbow click areas are siblings of the `Elbow`, not children, because `Elbow` reparents its children into `extra` ([Elbow.qml](/home/brad/projects/lcars_quickshell/shell/lcars/Elbow.qml:87-90)).
- Applets that open a panel use `IconApplet` ([DesignConventions.md](/home/brad/projects/lcars_quickshell/DesignConventions.md:20-26, 48)).
- Time comes from the shared `Time` service, which wraps Quickshell's `SystemClock` ([Time.qml](/home/brad/projects/lcars_quickshell/shell/services/Time.qml:19)).
- Qt Quick Controls provides `MonthGrid`, `DayOfWeekRow`, and `WeekNumberColumn`. There is no calendar widget in Quickshell or Qt Quick Controls itself.
- There is no lock icon in the top-left elbow. The earlier "lock" reference did not match anything in the code.

## Risks

- The stardate and clock sit inside the elbow, so the click area must not break the rail layout or the clock's display.
- The applet must stay clear of the rail and elbows while it animates (see DesignConventions.md:114).
- Qt Controls calendar types must be available in the bundled Qt runtime; Quickshell 0.2.1 loaded both calendar controls without QML errors.
- Validation includes loading the QML in the running shell and checking its logs. No QML lint or test command has been confirmed for this repo.

## Implementation checklist

- [x] **Settle decisions** — trigger, presentation, and content confirmed by the user.
- [x] **Build the calendar panel** — composed `MonthGrid` and `DayOfWeekRow` with an LCARS header, previous/next month and year controls, weekend date coloring, and the mockup's informational right rail. Omitted the redundant `WeekNumberColumn` because the rail shows ISO week information. Verified the Gallery loads under Quickshell 0.2.1 without calendar QML errors.
- [x] **Wire the top-left elbow trigger** — make the primary-screen elbow interactive, following the ACCESS pattern, and open the calendar in an anchored, animated `PopupWindow`. The full shell loads without calendar QML errors; the user confirmed toggle, outside-click, and Escape behavior. Depends on the panel build.
- [x] **Create initial mockup** — saved as `mockups/ver03/calendar-panel.svg`; SVG XML and December 2026 weekday alignment validated. The segmented 150 px right rail aligns with the full-size elbow and shows ISO week, leap-year status, and year progress.
- [x] **Approve the LCARS look** — the user approved the final mockup as the implementation go-by.
- [x] **Update documentation** — added the calendar panel convention, Gallery entry, and implementation/validation status to `PLAN.md`.

## Verification criteria

### Can be verified without user intervention

- **Mockup:** `mockups/ver03/calendar-panel.svg` parses as XML; the right and bottom rails each have three separated segments; the 150 px right rail aligns with the lower-right elbow, which matches the main-frame geometry (150 px vertical arm, 14 px horizontal arm, 32 px outer radius, 14 px inner radius). For the displayed date, verify ISO week 50 (Dec 7–13), common year (365 days), and year progress 343/365 with 22 days left.
- **Runtime compatibility:** Quickshell loads `MonthGrid` and `DayOfWeekRow` from its bundled Qt Controls without import or QML errors.
- **Calendar correctness:** confirm year controls preserve the displayed month, weekend dates use the alternate color, and current local month/year, locale weekday alignment, adjacent-month dates, December/January rollover, and February in a leap year remain correct.

### Requires user intervention

- **Visual direction:** the user approved the mockup as the implementation go-by.
- **Live interaction (verified by user):** on the primary screen, the top-left elbow toggles the panel; outside-click and Escape dismiss it.
- **Year navigation and weekend colors (verified by user):** year buttons change the year while preserving the month; Saturday/Sunday numbers use the alternate color and today's highlight remains clear.
- **Month navigation:** verify previous/next month still moves one month at a time.
- **Rail spacing (verified by user after adjustment):** the top ISO-week and bottom year-progress segments no longer overlap.
- **Remaining layout checks:** review default and compact scales, clock/stardate visibility, rail/elbow clearance, and absence of the trigger on secondary screens.

Record results before marking the relevant checklist items complete; do not treat an unrun check as passing.

## Checklist workflow

Once implementation is explicitly authorized, use this checklist to choose the next increment: select the first unchecked item whose prerequisites are complete. Mark it in progress before starting, then update it immediately after its completion checks pass. Record blockers or agreed scope changes here; do not skip unchecked work or add out-of-scope work without confirming with the user.
