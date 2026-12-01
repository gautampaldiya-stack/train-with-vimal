# D-92 · Rest day with exercises (counted as a workout)

**Date:** 2026-12-01 · **Asked by:** Probid ("rest day pe coach exercise de sakte hai… khali rahe to bhi ok")

## Decision
- A `ProgramDay` with `is_rest = true` may have exercises. They are light work (cardio, mobility) and count like a workout.
- Library builder: Add exercise on every day; "Make rest day" keeps the exercises as optional work (remove them for
  an empty day). Client plan editor: Rest keeps the exercises; "Add optional exercise" on an empty rest day.
- Client: `/me/train/` returns the rest day's exercises (day stays `is_rest`, named by its work, e.g. "Cardio");
  Train shows "Rest day · Cardio" with an optional note and Start workout. `/me/home/` strip marks the day
  `rest_work` (shown and counted like a workout).
- Counting: Probid chose "Normal workout jaisa" on the card (1 Dec). `ProgramDay.has_workout` = workout day, or a
  rest day with exercises. Adherence (`planned_workout_days`), the workout reminder, the coach's "didn't train"
  notice, Progress missed rows, check-in review and Home "X of Y workouts" all use it. An empty rest day is a plain
  rest day. Home strip flag: `rest_work` (card "Rest day workout").
- Old data: a day made rest earlier with hidden exercises now shows them and counts them as a workout. No migration.
