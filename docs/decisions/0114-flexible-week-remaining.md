# D-114 · Flexible week: any workout of this week on any day, Remaining page, admin "This week"

**Date:** 2026-12-09 · **Asked by:** Probid (after talking with Vimal). Builds on D-113 (`WorkoutLog.for_date`).

## Rule
- Any planned workout of THIS week (Monday to Sunday, earlier or later day) can be done today: **Start as today**.
  It counts for its own day and is logged on today. Never last week; nothing carries to next week.
- **One workout a day.** Once a workout is finished today, nothing else starts today (not a remaining one, and not
  today's own if another day's was done).
- Changes happen **only when the workout is finished**. Started and left = nothing moves.
- When Thursday's workout is done on Wednesday: Wednesday's card shows Thursday's workout, done ("Thursday's workout,
  done today"); Wednesday's own goes to **Remaining**; Thursday's card is empty with one line ("Thursday's workout
  (Lower A) was done early, on Wednesday 9 Dec"). Tuesday done on Wednesday: "Missed on Tuesday. Its workout was done
  on Wednesday".
- Done workouts of this week can still be edited (Edit workout), as before.
- Swap day is gone from the client app (Remaining does the same, more freely). The coach's Swap days stays.

## Follow-ups (Probid 9 Dec, same day)
- The day whose workout moved: no Edit workout there, and no tick in the strip (the strip ticks the dates a workout
  was really finished on).
- Remaining page: no info banner; a disabled Start as today says why in a toast on tap.
- Today's finished card: ONE button, **Edit workout**, which opens the logger again (add / change sets). A past
  day's Edit workout opens the edit page. ("Log more sets" removed.)
- Remaining never carries to next week; admin / coach see earlier weeks with ‹ › on "This week" (`?week=`): days
  left undone show "Not done", and a "Not done that week" list.

## API
- `GET me/train/?date=`: `done_for` (another day's workout shown on this day), `today_done`, `can_catch_up` now for
  any other day of this week (not today) when today has no finished workout and nothing is running. A day whose own
  workout was finished on it shows that; else another day's done on it; else its own done elsewhere ("Done on").
  Strip `done` also ticks a day where any workout was finished.
- `GET me/train/remaining/`: `items` [{date, program_day, name, exercises, sets, past, today}], `today_done`,
  `in_progress`. Today's own is listed only after another day's workout was done today.
- `POST me/workouts/` (+ `sync/`) with `for_date`: 400 when today already has a finished workout, when `for_date` is
  today / outside this week, not that day's workout, or that day is done. Today's own after a catch-up today: 400.
- Staff `GET clients/<id>/train/week/`: `planned`, `done`, `remaining`, `moved`, `days` [{date, planned, status
  (done / done_for / moved / missed / pushed / today / upcoming / rest), done_name, done_for, done_on}].
- Missed-yesterday reminder skips a day on which any workout was finished.

## App
- Client Train: **Remaining** next to History (page `/train/remaining`, list + Start as today, disabled with a note
  once today's workout is done). Today's card: **Start today**. Other days of this week: **Start as today** (missed
  days also Log for <day>). Rest day today: Remaining workouts button.
- Admin / coach: client profile → Package → Workout starts with **This week**: one line per date (what was really
  done on it, "Done · for Thu", "Moved to Wed", Missed, Remaining, Rest), then Remaining as chips.
  Logs → Workouts rows done for another day carry "For Thu".
