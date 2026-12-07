# Keep Screen On — design (small change)

Approved 2026-12-07.

## Why

Occasionally (a one-off, e.g. a Saturday) the user needs the display to stay awake
outside the weekly schedule. Today the only way is to add the day in Settings and
remember to remove it later. The user wants one click that ends by itself, without
learning another tool (`caffeinate`). Teams status doesn't matter for this.

## Goals / non-goals

- Goal: one-click, time-limited "keep the display awake", available in any run state.
- Goal: ends automatically; never requires touching the schedule.
- Non-goal: Teams presence, mouse jiggling, random breaks.
- Non-goals (for now): "until I turn it off", custom durations, a *new* menu-bar icon.
- Amended 2026-12-07 after testing: the existing solid ("active") icon shows whenever
  Jiggle-X influences the screen, i.e. while active **or** while Keep Screen On is on;
  the tooltip then reads "Screen on until …".
- Anti-goal: the screen staying on overnight because the user forgot to turn it off.

## Approaches

- **A. Keep Screen On override using the power assertion (chosen).** Reuses
  `PowerAssertionNudger` (`IOPMAssertionDeclareUserActivity`): keeps the display
  on and holds off screensaver/idle lock, moves nothing, needs no Accessibility.
- B. "Run Now for X hours" with full jiggling: dropped because random breaks
  stop nudging for up to 15 min, so the display could sleep mid-break.
- C. One-off extra days in Settings: dropped because it still needs planning ahead
  and a trip to Settings.

## Design

- **Menu (left-click status menu):** a **Keep Screen On ▸** submenu with
  **1 hour / 2 hours / 4 hours / Rest of today** (rest of today = local midnight),
  shown in every run state. While on, the menu shows a status line
  "Screen on until 3:40 PM" and **Stop Keeping Screen On** in place of the submenu.
- **Behavior:** on every 15 s tick while the override is unexpired, declare user
  activity via the power assertion (regardless of idle time or run state). At
  expiry, clear it and release the assertion.
- **Independence:** a separate override alongside `PauseState`. It doesn't change
  `RunState`, pausing, or the schedule. During working hours both simply run.
- **Persistence:** the end time is stored in UserDefaults; a relaunch keeps it
  until then; an expired or invalid value reads as off.
- **Logging:** start (with end time), stop, and expiry are logged.

## Left to the builder

Exact type/property names, where the override lives (persistence + controller),
how the status menu is assembled, and test layout — following existing patterns
(`PauseState`, `MenuContent`, fakes in `ActivityControllerTests`).
