# D-100 · Circuit in a plan day (tracker P)

**Date:** 2026-12-01 · **Asked by:** Probid ("jaise cardio aata hai, waise"; "Ab next vo kaam start karo circuit wala")

## What
A coach can put a **circuit** in any workout day: a few exercises done one after another (one round), for N rounds,
with a rest between exercises (default none) and a rest between rounds.

## How it is stored
- `ProgramExercise.circuit` (JSON, migration training 0016): `{key, name, rounds, rest_exercises, rest_rounds}`.
  Every exercise of the circuit carries the same object; `key` (C1, C2 …) groups them on the day.
- A circuit exercise's `sets` = the rounds, `superset_group` is empty. The server makes this true on every save
  (`services.normalize_circuits`: the first exercise's settings win), so a broken client can not save two answers.
- Rules (400 otherwise): key 1–4 chars, name up to 40 (default "Circuit"), rounds 1–12, rest between exercises
  0–300 s, rest between rounds 0–600 s.
- Nothing new is stored for logging: a round = set number N of every exercise of the circuit. Round times come from
  the sets' `done_at`; rest planned / rested from the sets' `rest_planned` / `rest_actual` (G49).
  `me/workouts/<id>/` and `clients/<id>/workouts/<id>/` return `circuits`: per circuit its plan and per round
  `{round, done, seconds, rest_planned, rest_actual, sets: [{exercise_name, log_type, reps, weight_kg, seconds, done …}]}`.
- Volume (P4): in a circuit only weight × reps counts; a bodyweight exercise there adds only its added load
  (`calc.set_volume`, the logger's `setVolume`). Timed exercises never count.

## Screens
- **Program builder** and **client profile → Workout → Edit for X**: "Add circuit" next to Add exercise (and day ⋯).
  The **Add / Edit circuit** drawer: name, rounds, rest between exercises / rounds (wheels), exercises in order with
  Reps or time and an optional weight, ↑ ↓ ×. At least 2 exercises.
- A circuit shows as a green band (name, "3 rounds · 15 s between exercises · 1 min between rounds", ⋯ Edit circuit /
  Move up / Move down / Ungroup / Delete circuit) with its exercises under it in green, numbered 1, 2, 3.
- An exercise of a circuit: Edit exercise has no Sets or rest fields (a green line says they come from the circuit);
  ↑ ↓ stay inside the circuit; no superset. A normal exercise moved past a circuit jumps over the whole circuit.
  Removing one so only one is left turns that one back into a normal exercise. Ungroup keeps the exercises
  (sets = rounds, rest = the rest between rounds).
- **Client logger**: one card: the circuit band, then ROUND 1, ROUND 2 … each with every exercise's set row
  (Previous, boxes, ✓, its rest line). A round is done by itself when its last exercise is ticked ("Round 1 done ·
  Round time 2:10" toast, "✓ Done · 2:10" on the round line). The rest timer starts between exercises (only when
  the coach set one) and between rounds, in the normal rest sheet ("Finisher · after round 1"). Next up follows the
  circuit round by round. "+ ADD ROUND" adds a set to every exercise. Under the workout clock: "Round 2 · 0:45".
  Exercise ⋯ has no Rest timers for a circuit exercise.
- **Client history** and **coach Logs → workout**: a circuit card round by round (time, each exercise's reps / weight
  or Not done, "Rest 1:00 planned · 0:58 rested"). The circuit's exercises are not listed again below it.
- Train day list: a "Circuit · Finisher" block with "3 exercises · 3 rounds".

## Not changed
- Finished workout edit (H) lists the circuit's exercises like any exercise, set by set (same data).
- No board for the circuit; built from WORK-TRACKER P and the builder / logger style.
