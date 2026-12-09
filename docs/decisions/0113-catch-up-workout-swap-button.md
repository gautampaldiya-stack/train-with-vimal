# D-113 · Missed workout done later is logged on the real day; Swap day button on the card; "Contact to the Management"

**Date:** 2026-12-09 · **Asked by:** Vimal (via Probid), answers by Probid the same day.

## Rule (Vimal)
A client misses Monday's workout and does it on Tuesday. The log must show **Tuesday** (the day it was really done),
and Monday's planned workout counts as done. Probid's answers:
- (a) The rest day does **not** move: the plan stays the same, nothing shifts.
- (b) The old "Log this workout" for a past day stays (done that day, logged later).
- (c) Only **this week** (Monday on). Last week's missed workouts can not be done later.

## How it works
- `WorkoutLog.for_date` (migration `training 0019`): the planned day a catch-up covers. `date` stays the real day.
  Null for a normal workout.
- `training.services.done_days(client, lo, hi)` = days whose planned workout is done = `Coalesce(for_date, date)` of
  completed logs. Used by the week strip, adherence (`metrics.plan_adherence`), trainer home, check-in review,
  client page, Progress, reminders and automations, so the planned day counts and the real day does not count twice.
- `POST me/workouts/ {program_day, for_date}` and offline `me/workouts/sync/` accept `for_date`; it is refused (400,
  field `for_date`) when the day is not in this week before today, the day's planned workout is not that
  `program_day`, or that day is already done.
- `GET me/train/?date=` gives `can_catch_up`; `completed_today` of a past day is its catch-up too (with `date` =
  the real day). Today's own card is not marked done by a catch-up.
- Staff workout list: a catch-up row shows the real date plus `for_date`; the planned day is not shown as missed.

## App
- Train, a missed past day of this week: "Not done. You can do it today: it counts for Tuesday and shows on today's
  date." + **Log for Tue** (out) and **Start today** (primary). Start today opens the start sheet with
  that day's workout and a note "Tuesday's workout. It counts for Tuesday and is logged on today, Wed 9 Dec."
  (`/train/workout?start=<day>&for=yyyy-mm-dd`). Offline it is kept on the phone with today's date and `for_date`.
- A past day done later shows "Done on Wed 9 Dec · 30 min · N sets". The day it was done (today's card) shows
  "Today you did Tuesday's workout" (`GET me/train/` field `caught_up` [{id, for_date, name}]).
- Less clutter (Probid 9 Dec): another day's card has no "N of M exercises done" bar; the missed card says "Missed.
  Do it today, it counts for Tuesday." with Log for Tue + Start today in one row (Today in the strip goes back).
- **Swap day**: out of the ⋯ menu (removed) onto today's card: progress on top, Swap day left, Start workout right.
  On a rest day today it sits under the rest note. Hidden while a workout runs or after today's is done.
- Client Help & support / login help: "contact the gym", "Gym front desk", "Call the gym", "front desk",
  "gym team" → "Contact to the Management" / "the management".
