# D-92 · Rest day with optional exercises

**Date:** 2026-12-01 · **Asked by:** Probid ("rest day pe coach exercise de sakte hai… khali rahe to bhi ok")

## Decision
- A `ProgramDay` with `is_rest = true` may have exercises. They are optional light work (cardio, mobility).
- Library builder: Add exercise on every day; "Make rest day" keeps the exercises as optional work (remove them for
  an empty day). Client plan editor: Rest keeps the exercises; "Add optional exercise" on an empty rest day.
- Client: `/me/train/` returns the rest day's exercises (day stays `is_rest`, named by its work, e.g. "Cardio");
  Train shows "Rest day · Cardio" with an optional note and Start workout. `/me/home/` strip marks the day
  `optional` (shown like a workout, not counted in "X of Y workouts done").
- Adherence (`planned_workout_days`), workout reminders and "missed" rows still skip rest days, so a skipped
  optional workout is never missed. Probid was asked on a card (Optional vs normal workout); built as Optional,
  the recommended answer, until he says otherwise.
- Old data: a day made rest earlier with hidden exercises now shows them as optional work. No migration.
