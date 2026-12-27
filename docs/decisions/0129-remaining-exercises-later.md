# D-129 · Remaining exercises of a finished workout, logged later as their own log

**Date:** 2026-12-23 · **Asked by:** Probid (voice note: Monday's workout done on Tuesday, 4-5 core exercises not
logged; Edit workout does not show them, the card shows them as if done, Remaining → Start as today showed Monday's
workout on Tuesday's row)

## Causes found
- Finishing a workout deletes every set that was not ticked (`finish_workout`), so Edit workout only had the logged
  exercises and nothing remembered what was left.
- `GET me/train/?date=` for a day with another day's workout done on it swaps the day plan to that workout. The day
  card listed all its planned exercises (done or not), and the Start sheet opened from Remaining (which loads that
  date) showed the swapped workout (Upper A) instead of the day's own one (Lower A).
- The open day card row opened the exercise page on a tap of the whole row, which Probid did not find.

## What
- **Remaining on the card.** A finished workout's planned exercises with no ticked set (and not skipped with a
  replacement) are "left". The day card (phone Layout 2, Layout 1, web) shows the logged ones with a green ✓, then a
  label line "REMAINING · 2 EXERCISES" with **Log now** and those exercises (muted). Only when something is left.
- **? icon.** Each exercise row on the open day card ends with a ? that opens the exercise page (About, History,
  Charts, Records). The row itself does not open it.
- **Log now = its own log.** It opens the Start sheet with only the left exercises ("The remaining exercises of this
  workout. They are logged on today, Wed 23 Dec, as their own log.") and then the logger with only them. It is saved
  as a new workout on the day it is done (`date` = today), `part_of` = the earlier one, `for_date` = the earlier one's
  planned day. The earlier log is not changed. History shows it as its own card with a "Remaining" tag; coach logs
  show a "Remaining exercises" badge.
- **Afterwards.** The day card ticks them with "Done Wed"; its "x of y sets" adds the later sets. Edit workout of the
  earlier log shows "REMAINING" (with Log now) while something is left, and "LOGGED LATER" rows (date, exercises,
  Edit) for the later parts, each with every exercise logged then ("3 × Push-up · BW+30 × 10").
- **Web / Layout 1** with exercises left: the done ones are plain rows too ("DONE · 2 EXERCISES", ✓, ?), like the
  remaining ones below (Probid 23 Dec), instead of the block cards. A later part is edited on its own (Edit page says "Remaining exercises of the workout done
  on Tue 22 Dec").
- **Rules (Probid OK'd the defaults, 23 Dec).** Allowed on a day that already has a workout: a later part is not "one
  workout a day", gives no strip tick and never becomes that day's card. Only while the planned day is in this week
  (Monday to Sunday) and nothing is running. Nothing carries to next week.
- **Start sheet from Remaining** loads the day's own workout (`own=1`), so Tuesday's row shows Lower A.
- **Logger of a running catch-up or part** (after an app restart / reload) loads that workout's own day and exercises
  (`workout=<id>`), not today's plan; Log more sets (reopen) does the same.

## How (data / API)
- `WorkoutLog.part_of` (FK self, null, `parts`), migration training 0020 (runs at api start).
- `services.left_exercises(wl)`, `can_log_left(wl)`, `start_part(client, parent)`; `worked_on`, strip ticks, week
  status, `_catch_up_date` and the coach dashboard week ignore parts.
- `POST me/workouts/ {part_of}` → 201 the new part (only left exercises); 400 `part_of` when not the client's,
  nothing left, or not this week; a running workout is returned (200) instead.
- `GET me/train/` adds `left` {workout, count, can_log}, `parts` [{id, date, sets_done, exercises}], per exercise
  `left` and `done_on`; `in_progress` adds `for_date`, `part_of`. Query `own=1`, `workout=<id>`, `part=<id>`.
- Workout detail / edit adds `part_of` {id, name, date, for_date}, `remaining` {exercises, can_log}, `parts`; rows
  (client history, coach logs) add `part_of`.
- Tests: `tests/test_remaining_exercises_dec23.py`.

## Phone test follow-ups (24–26 Dec 2026)
- Restart while a part / catch-up runs: `WorkoutController.revive()` loads `workout=<id>`; `TrainController.loadNow()`
  waits for a running load (Fresh) so the logger never builds from a stale day.
- `GET me/workouts/?whole=1` leaves parts out (finish "Nth workout" count); a part's finish says
  "Remaining exercises of <day> done".
- Today's card: a running catch-up / part (`LiveWorkout.other`) is not "Continue workout"; Start today disabled.
- Bodyweight added load: the grey +kg placeholder comes only from a previous set with reps; the finish line rounds
  like the logger box (`_bwLine`).
- Finish page (Probid 26 Dec "simple"): header, one summary card (numbers + best sets), one card (effort + note).
  The ClientWorkout board still shows the older finish sheet; the app follows Probid's ask.
- Logger: no group header line ("STRENGTH · n exercises", Reorder); reorder = long-press name or ⋯ menu.
- 27 Dec: a weight exercise with no weight typed (no previous, no target) can't be completed; the Finish sheet says
  "<name> has no weight, so its n sets are not saved. Type the weight to count them." Boards now show the simple
  finish page (ClientWorkout / ClientWorkoutWeb, twv.css .cd2).
- 27 Dec (Probid): a workout is finished only with at least one ticked set (Finish sheet: Keep going / Cancel workout;
  server 400 `sets` on finish, not after "Log more sets", the 3-hour auto save already discards empty ones).
  A set with 0 kg (not bodyweight), 0 reps or 0 s can't be ticked. The Finish sheet marks such an exercise
  "No weight · not saved" under its name instead of a paragraph.
- 27 Dec later (Probid): with no ticked set the Finish sheet shows only the line and Keep going / Cancel workout,
  never the exercise list or Complete unfinished sets (greyed values don't make a workout).
