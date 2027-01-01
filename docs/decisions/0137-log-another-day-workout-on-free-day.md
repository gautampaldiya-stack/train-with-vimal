# D-137 · A free past day can hold another day's workout; Remaining lists today's own workout too

**Date:** 2027-01-01 · **Asked by:** Probid ("thursday ko rest tha... us din me aaj ka karna hai and fir friday me
saturday ka kar dunga... remaining me friday (aaj ka) me thursday ya kisi aur din ko kar pau, esa bhi option ho")

## Problem
Thursday was a rest day and the client did Friday's (today's) workout on it. There was no way to log that:
- tapping Thursday on Train showed only the rest message;
- Remaining did not list today's own workout (it is on today's card), so "Log on Thursday" was not offered for it.
Later days (Saturday) were already in Remaining with "Start now, as today" and "Log on <free earlier day>" (D-132).

## What
- **Train, a free past day of this week** (rest day, or a missed day; no finished workout on it, nothing running):
  - rest day: **Log a workout ▾** (phone week list: under the rest note; strip layout / web: right of Back to today);
  - missed day: **Log another ▾** next to its own Start as today / Log this workout.
  - The dropdown (phone too, not a sheet), header "DONE ON THURSDAY": today's workout first ("Counts for today"),
    then later days, then other missed days ("Counts for Monday"), each with its day on the right.
  - A pick opens the Log workout page with that day's own plan, saved on the tapped day: "Friday's workout, done
    on Thursday". It counts for its own day (`for_date`), like D-132.
- **Remaining** lists today's own workout ("TODAY'S WORKOUT") too. Its Start as ▾: Start now, as today (a normal
  start of today's workout) and "Done on another day: Log on Thursday · Counts for today".
- After Friday's is logged on Thursday: Thursday row = Lower A Done "Friday's workout"; Today = "No workout, Friday's
  workout (Lower A) was done early, on Thursday 31 Dec"; today is still free, so Saturday's can be started today
  from its row or Remaining (one workout a day still holds).

## Follow-up (Probid, same day, on the screenshots)
- Train day cards: lighter shadow (`AppShadows.dayCard`, was `menu`), phone open row and wide day card.
- Phone week list: the "This week · n of m workouts done · k remaining" line and its bars are gone. The remaining
  count sits on the Remaining button (small blue number, hidden at 0) and "✓ n of m done" is right of the title.

## Backend
- `services.remaining_workouts(..., with_today=True)` (Remaining page only; the coach's This week card unchanged).
- `services.log_here(client, day)` → `me/train/?date=` `log_here` [{date, program_day, name, exercises, sets, past,
  today}]: empty unless the day is a free day before today of this week and no workout is running.
- `me/workouts/past/` already allowed `for_date` on today / a later day of this week; no change, no migration.
- Tests: `tests/test_log_here_jan1.py`; `test_catch_up_dec9` now expects today's own in Remaining.

## Not changed
One workout a day, this week only (Mon–Sun), nothing from last week. Coach / admin screens.
