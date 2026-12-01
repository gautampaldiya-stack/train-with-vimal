# D-91 · Plan: one set's own rest and an extra timer (tracker M75)

**Date:** 2026-12-01 · **Asked by:** Probid ("75 karo")

## Decision
- `ProgramExercise.set_rests` (JSON): `[{"set": n, "rest": seconds | null, "extra": seconds | null, "extra_label": "Walk"}]`.
  `rest` null = the exercise's rest for the set's type (working / warm-up / drop, D-90). Each value up to 300 s,
  extra at least 1 s, name up to 24 letters, set numbers 1..sets once each. Rows for sets the plan no longer has are
  dropped on save.
- Set in both places: library plan "Edit sets and rest" and client profile → plan → Edit exercise drawer
  ("Rest for each set"). Copies of a plan (duplicate, client copy) keep it (`EXERCISE_FIELDS`).
- Logger order for the rest after a set: the client's own "this set" rest → the plan's set rest → the exercise's
  rest by set type (client's per-exercise timers unless locked).
- The extra timer starts by itself when the rest runs out, in the same rest bar / sheet with its name. Skip ends
  both. If the client turns the set's rest Off, the extra timer is off too. `rest_planned` and the coach's
  `rest_coach` = rest + extra, so Logs compare like for like; `rest_actual` counts from the first timer.
- Circuit (tracker P) is not part of this; Probid will say when (1 Dec card: "Baad me, pehle 75").
