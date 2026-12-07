# Keep Screen On Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A one-click, time-limited "Keep Screen On" override in the status menu that keeps the display awake in any run state, without moving the mouse.

**Architecture:** A persisted end date (`keepScreenOnUntil`) sits beside `PauseState`. `ActivityController.tick()` declares user activity through a dedicated `PowerAssertionNudger` while that date is in the future, independent of `RunState`, and clears it at expiry. `MenuContent` supplies the pure strings/durations; `MenuBarManager` builds the submenu.

**Tech Stack:** Swift, AppKit (`NSMenu`), IOKit power assertions, XCTest.

**Spec:** `docs/superpowers/specs/2026-12-07-keep-screen-on-design.md`

## Global Constraints

- Durations exactly: **1 hour / 2 hours / 4 hours / Rest of today** (rest of today = next local midnight).
- Menu copy exactly: submenu `Keep Screen On`, status line `Screen on until <time>` (time via `Schedule.format`, e.g. `3:40 PM`), stop item `Stop Keeping Screen On`. All strings via `String(localized:)`.
- Never moves the mouse; never needs Accessibility; doesn't change `RunState`, `PauseState` or the schedule.
- No "until I turn it off", no custom durations, no new menu-bar icon.
- Build/test: `xcodebuild test -project JiggleX.xcodeproj -scheme JiggleX -destination 'platform=macOS' -derivedDataPath build`. New files are picked up automatically (no pbxproj edits).

## Review Focus

1. **App Nap outside working hours** — `NapPreventer` is only held while `.active`; with Keep Screen On on a Saturday the tick timer would be napped and the display would sleep. Expect nap prevention held while the override is on, in any state. (Task 2 test `testHoldsNapPreventionWhileScreenOnOutsideHours`.)
2. **Relaunch after the end time passed** — expect off, no activity declared. (Task 1 `testExpiredKeepScreenOnReadsAsNil`, Task 2 `testExpiresAndReleases`.)
3. **Immediate effect** — choosing a duration on a dark-ish screen must act now, not up to 15 s later. Expect `keepScreenOn(until:)` to declare once immediately. (Task 2 `testStartDeclaresImmediately`.)
4. **Run-state transitions** — pausing or leaving working hours releases the jiggle nudger; it must not release the screen waker. (Task 2 `testPauseDoesNotStopScreenOn`.)
5. **Rest of today on a DST day** — expect next local midnight, not now + 24 h. (Task 1 `testRestOfTodayEndsAtNextMidnightOnDSTDay`.)

---

### Task 1: Durations and persistence

**Files:**
- Create: `Shared/Models/KeepScreenOn.swift`
- Modify: `Shared/Constants.swift` (key), `Shared/Services/PersistenceManager.swift`
- Test: `JiggleXTests/KeepScreenOnTests.swift`, `JiggleXTests/PersistenceManagerTests.swift`

**Interfaces:**
- Produces: `enum KeepScreenOnDuration: CaseIterable { case oneHour, twoHours, fourHours, restOfToday }` with `var title: String` ("1 Hour"… see step 3) and `func endDate(from now: Date, calendar: Calendar) -> Date`.
- Produces: `Constants.Keys.keepScreenOnUntil = "keepScreenOnUntil"`; `PersistenceManager.keepScreenOnUntil: Date?` (stored as `Double` seconds since 1970; `nil` removes the key).

- [ ] **Step 1: Write failing tests** in `KeepScreenOnTests.swift`:

```swift
func testFixedDurations() {
    let now = date(2026, 12, 5, 13, 40)
    XCTAssertEqual(KeepScreenOnDuration.oneHour.endDate(from: now, calendar: newYorkCalendar), date(2026, 12, 5, 14, 40))
    XCTAssertEqual(KeepScreenOnDuration.twoHours.endDate(from: now, calendar: newYorkCalendar), date(2026, 12, 5, 15, 40))
    XCTAssertEqual(KeepScreenOnDuration.fourHours.endDate(from: now, calendar: newYorkCalendar), date(2026, 12, 5, 17, 40))
}
func testRestOfTodayEndsAtNextMidnight() {
    XCTAssertEqual(KeepScreenOnDuration.restOfToday.endDate(from: date(2026, 12, 5, 13, 40), calendar: newYorkCalendar),
                   date(2026, 12, 6, 0))
}
func testRestOfTodayEndsAtNextMidnightOnDSTDay() { // 2026-11-01 is 25 h long in New York
    XCTAssertEqual(KeepScreenOnDuration.restOfToday.endDate(from: date(2026, 11, 1, 0, 30), calendar: newYorkCalendar),
                   date(2026, 11, 2, 0))
}
func testTitles() {
    XCTAssertEqual(KeepScreenOnDuration.allCases.map(\.title), ["1 Hour", "2 Hours", "4 Hours", "Rest of Today"])
}
```

And in `PersistenceManagerTests` (class `PersistenceManagerTests`):

```swift
func testKeepScreenOnUntilRoundTripAndClear() {
    XCTAssertNil(persistence.keepScreenOnUntil)
    persistence.keepScreenOnUntil = date(2026, 12, 5, 15)
    XCTAssertEqual(PersistenceManager(defaults: defaults).keepScreenOnUntil, date(2026, 12, 5, 15))
    persistence.keepScreenOnUntil = nil
    XCTAssertNil(PersistenceManager(defaults: defaults).keepScreenOnUntil)
}
```

(`testExpiredKeepScreenOnReadsAsNil` lives in Task 2: expiry is the controller's job, persistence just stores the date.)

- [ ] **Step 2: Run tests, expect compile failure** (`KeepScreenOnDuration` undefined).
- [ ] **Step 3: Implement.** Titles are menu items, title case: `"1 Hour"`, `"2 Hours"`, `"4 Hours"`, `"Rest of Today"`. `restOfToday` = `calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))`; fixed ones add 1/2/4 h as seconds.
- [ ] **Step 4: Run the test command, expect all pass.**
- [ ] **Step 5: Commit** `feat: Keep Screen On durations and persistence`.

---

### Task 2: Controller behavior

**Files:**
- Modify: `Shared/Services/ActivityController.swift`, `JiggleX/AppDelegate.swift`
- Test: `JiggleXTests/KeepScreenOnControllerTests.swift` (reuse `FakeNudger`, `FakeClock`, `FakeNapPreventer`, `FakeEventLog`, `FakeIdleMonitor` from `ActivityControllerTests.swift`)

**Interfaces:**
- Consumes: `PersistenceManager.keepScreenOnUntil`.
- Produces: new init parameter `screenWaker: ActivityNudger` (placed after `nudger`; no default, so every call site is updated — `AppDelegate` passes a **new** `PowerAssertionNudger()`, not the one inside `MouseJiggleNudger`; existing tests pass a `FakeNudger()`).
- Produces: `var keepScreenOnUntil: Date? { get }` (nil when unset or expired at `clock.now()`), `func keepScreenOn(until: Date)`, `func stopKeepingScreenOn()`.

- [ ] **Step 1: Write failing tests** (Wednesday 10:00 = active; Saturday `date(2026, 12, 5, 13)` = outside hours):

```swift
func testStartDeclaresImmediately()            // keepScreenOn(until: now+3600) → screenWaker.nudges == 1, keepScreenOnUntil == now+3600, persisted
func testDeclaresEveryTickOutsideHoursRegardlessOfIdle() // Saturday, idle 0, 3 ticks → screenWaker.nudges == 1 + 3; jiggle nudger.nudges == 0; state == .outsideHours
func testExpiresAndReleases()                  // clock past end, tick → keepScreenOnUntil nil, persistence nil, screenWaker.releases == 1, no extra nudge, log "[Activity] Keep Screen On ended (expired)"
func testExpiredKeepScreenOnReadsAsNil()       // persistence set to a past date before makeController → keepScreenOnUntil nil, tick declares nothing
func testStopReleasesAndClears()               // stopKeepingScreenOn → nil, releases == 1, log "[Activity] Keep Screen On stopped"
func testPauseDoesNotStopScreenOn()            // active + on; pause(); tick → screenWaker.nudges increments, releases == 0
func testHoldsNapPreventionWhileScreenOnOutsideHours() // Saturday: isHeld false → keepScreenOn → true → expiry tick → false
func testNapPreventionStaysHeldWhenActiveAndScreenOnEnds() // weekday active + on, stop → isHeld still true
func testLogsStart()                           // log line "[Activity] Keep Screen On until <ISO8601 end>" — use `ISO8601DateFormatter().string(from:)` in both code and test
```

- [ ] **Step 2: Run, expect compile failure.**
- [ ] **Step 3: Implement.**
  - At the top of `tick()`, **before** `guard state == .active`, run the screen-on step: if persisted end exists and `now < end` → `screenWaker.declareActivity()`; if it exists and `now >= end` → clear persistence, `screenWaker.release()`, log expired.
  - Replace the two `napPreventer.begin()/end()` calls with one `updateNapPrevention()` that holds it iff `state == .active || keepScreenOnUntil != nil`; call it from `refresh()` (on state change), `keepScreenOn`, `stopKeepingScreenOn` and expiry.
  - `stop()` also releases `screenWaker`.
- [ ] **Step 4: Run the full test command, expect all pass** (including the existing `ActivityControllerTests` and `RandomBreakTests` with the extra init arg).
- [ ] **Step 5: Commit** `feat: Keep Screen On override in ActivityController`.

---

### Task 3: Menu, docs, manual check

**Files:**
- Modify: `JiggleX/MenuContent.swift`, `JiggleX/MenuBarManager.swift`, `CLAUDE.md`, `README.md`, `docs/manual-qa.md`
- Test: `JiggleXTests/MenuContentTests.swift`

**Interfaces:**
- Consumes: `KeepScreenOnDuration`, `ActivityController.keepScreenOnUntil / keepScreenOn(until:) / stopKeepingScreenOn()`.
- Produces: `MenuContent.screenOnStatus(until: Date, calendar: Calendar = .autoupdatingCurrent) -> String`.

- [ ] **Step 1: Write failing test:**

```swift
func testScreenOnStatus() {
    XCTAssertEqual(MenuContent.screenOnStatus(until: date(2026, 12, 5, 15, 40), calendar: cal), "Screen on until 3:40 PM")
}
```

- [ ] **Step 2: Run, expect compile failure.**
- [ ] **Step 3: Implement** `screenOnStatus` with `Schedule.format`. In `makeStatusMenu()`, after the Pause/Resume actions add a separator, then: if `controller.keepScreenOnUntil` is set → disabled item with `screenOnStatus` + item `Stop Keeping Screen On`; else a `Keep Screen On` item whose submenu has one item per `KeepScreenOnDuration.allCases` (store the case index in `tag`; the action computes `endDate(from: Date(), calendar: .autoupdatingCurrent)` and calls `keepScreenOn(until:)`).
- [ ] **Step 4: Run the full test command, expect all pass.**
- [ ] **Step 5: Docs.** `CLAUDE.md`: a short **Keep Screen On** paragraph under "How it keeps you Available" (separate `PowerAssertionNudger`, any state, holds nap prevention, persisted `keepScreenOnUntil`) and add `KeepScreenOn.swift` to the Models line. `README.md`: one bullet under "How it works". `docs/manual-qa.md`: a check — outside hours, choose 1 Hour, confirm status line, display stays awake past its sleep setting, Stop works, relaunch keeps it.
- [ ] **Step 6: Build, relaunch the app** (`pkill -x Jiggle-X; xcodebuild build … ; open build/Build/Products/Debug/Jiggle-X.app`) and confirm via `pmset -g assertions | grep -i jiggle` that a `UserIsActive` assertion appears after choosing 1 Hour and the log has `Keep Screen On until …`.
- [ ] **Step 7: Commit** `feat: Keep Screen On menu`.
