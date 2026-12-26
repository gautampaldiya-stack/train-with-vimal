# D-132 · Remaining → Start as today: pick the day (its own day, today, or another day of this week)

**Date:** 2026-12-26 · **Asked by:** Probid (voice note: Tuesday and Wednesday stayed missed because the workout was
done but not logged; from Remaining he wants to log it on that same day, on today, or on another day like Thursday)

## What
- **Remaining page:** the card button is now **Start as** (Probid 26 Dec: new name, was Start as today) with a ▾ (no play icon, so it fits a phone row).
  A tap opens a small dropdown under the button (phone and web, not a sheet):
  - **Start now, as today** — "Log it live, on Sat 26 Dec": the live logger, as before (D-114). When today's workout
    is done or one is running, the row says so and a tap shows the toast.
  - **Log for Wednesday** — "Done on Wednesday, not logged": only for a missed day with no workout on it. Opens the
    Log workout page (start / end time + sets) with the day's own workout, saved on that day.
  - **DONE ON ANOTHER DAY** — one row per day of THIS week before today with no workout finished on it: "Log on
    Thursday · 24 Dec · Counts for Wednesday". Opens Log workout with Wednesday's workout; the page says
    "Wednesday's workout, done on Thursday"; the confirm says "1 set will be saved to Thursday, 24 Dec, as
    Wednesday's workout." It is saved on Thursday and counts for Wednesday (`for_date`), like a catch-up.
  - Nothing to pick (today done and no free day): the button is disabled, a tap explains (toast), as before.
- **Afterwards:** Wednesday leaves Remaining; Thursday is taken (one workout a day) and drops from the dropdown;
  Thursday's own workout stays in Remaining. Train week list: Wed "No workout · Upper A done on Thursday", Thu
  "Upper A · Wednesday's workout · Done". Coach This week: Thu "done_for", Wed "moved".
- **Rules:** both days in this week (Monday to Sunday); never today (today = Start now), never a later day, never
  last week. A day with a finished workout is never offered (parts of D-129 do not count).

## How
- `POST me/workouts/past/` takes `for_date` (optional). With it: `date` must be a day of this week before today,
  `for_date` in this week, `program_day` must be that day's planned workout. Always now (with or without
  `for_date`): 400 `date` when that day already has a finished workout (one workout a day), 400 `date` when the
  planned workout is already done (elsewhere). `for_date` = `date` is the same as no `for_date`.
- `services.log_past_workout(..., for_date=)` saves `for_date`; `services.free_past_days(client)`.
- `GET me/train/remaining/` adds `log_days` [dates before today of this week with no finished workout].
- App: `train_remaining.dart` (`_pickDay`, `_logOn`: loads `me/train/?date=<day>&own=1`), `showLogPastWorkout(..., on:)`
  in `workout_edit.dart`.
- Board: `design/screens/ClientTrainRemaining.dc.html` (Remaining page with the dropdown open).
- Tests: `tests/test_remaining_pick_day_dec26.py`.
