# D-103 · Workout logger: groups + client's own order; Help & support contact from Settings

**Date:** 2026-12-02 · **Asked by:** Probid (new list of 2 Dec, items 2 and 4)

## Logger groups
- The logger shows the plan day's groups like the Train page: a small header **CORE · 2 exercises**,
  **STRENGTH · 3 exercises**, **SUPERSET A**, **CARDIO** (pre-workout), each with a **Reorder** link. A circuit keeps
  its own round-by-round card (D-100), so it gets no extra header.
- Group names come from `TrainEx.blockName` (Circuit · name / Superset X / Cardio / Core / Strength), the same
  rule the Train page uses.

## Client reorders, the order is saved
- **Reorder exercises** sheet (group header link, workout ⋯, exercise ⋯): every group as a card with ↑ ↓ to move
  the group, and ↑ ↓ on each exercise to move it inside its group. Cancel / **Save order** → toast "Order saved".
  Exercises never jump between groups (a circuit's exercises change the round order).
- The client's plan does not change (clients log, they never change their plan): the order is saved **on the
  workout only**: `WorkoutLog.order` = list of exercise ids (migration `training 0017`), sent with the logger state
  (`PUT me/workouts/<id>/state/` → `order`, max 60 ids, deduplicated, unknown → 400), kept offline in the outbox
  and the local cache, and read back when the logger reopens.
- Client History (workout detail) and the coach's workout log show the exercises in that order; without one they
  keep the old order (done order).

## Reorder sheet is flat (Probid 2 Dec, after the first screenshots)
- No card or box around a group and no inner left / right padding: group title (CORE · 1) with its ↑ ↓, then its
  exercises one per line with a divider line, same in the web modal and the phone sheet.

## Keyboard on web (Probid 2 Dec)
- Every tappable built on `Hover` (buttons, rows, chips, icon buttons, menu rows) is now in the Tab order: Tab /
  Shift+Tab move, the focused one shows its hover look, Enter or Space taps it (web Enter = ButtonActivateIntent),
  Esc closes dialogs and sheets (Flutter's own DismissIntent). A disabled one is skipped. Text fields already worked.
  Test: `app/test/hover_keyboard_test.dart`.

## Red console lines in web DEBUG (Probid's screenshot)
- `net::ERR_INSUFFICIENT_RESOURCES` for many `*.dart.lib.js` files, then "was previously defined but DDC is not
  currently executing a hot reload": Flutter's debug loader asks Chrome for 1000 scripts at once (about 1,900 in
  this app); Chrome refuses some and the retries print the second error. Not an app bug, release builds load one
  file. Fix for local debug: `app/tool/web_debug.bat` sets `LUCI_CONTEXT=1`, which makes Flutter use its CI pool of
  100 (checked: `maxRequestPoolSize = 100` in the served bootstrap).

## Help & support contact
- Settings → General → Gym profile has a **Help & support** part: **WhatsApp** (blank = same as phone) and
  **Gym hours** (60 characters). Phone and WhatsApp fields keep "+91 98200 12345" as typed (+, digits, spaces).
- The client Help & support sheet shows Gym front desk (phone · hours), WhatsApp and Email from these values
  (`me/account/` → `gym.whatsapp`, `gym.hours`); the About page already reads `gym/`.
- Only admin edits them (trainer / client → 403); validation: phone pattern for WhatsApp, max 60 for hours.
