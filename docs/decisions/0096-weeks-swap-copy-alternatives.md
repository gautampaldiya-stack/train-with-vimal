# D-96 · Plan weeks, swap days, copy week to…, import, exercise alternatives

**Date:** 2026-12-01 · **Asked by:** Probid (tracker Q1–Q4 + "excercise ka alternative ... food swap jesa, 3-4 max")

## Decision
- **Weeks in the client's plan edit** (client profile → Plans → Workout → Edit for <client>): W1…Wn pills, "W7 · Now"
  marks this week, a dot on a week with changes. "Carry to later weeks" (on by default): a changed day goes to the
  same day of every later week, stopping at a week where that day was changed too. Off = only that week.
- **Copy week to…** (program builder week ⋯): pick any weeks (or "All later weeks", or "A new week"). A week that
  already has exercises asks before overwrite; the toast has Undo. "Copy week" (next week) stays.
- **Import from a plan** (builder day ⋯ and client plan edit): pick one of the client's plans (current / next /
  past) or a library program, then week and day, tick exercises; they come in as new rows with the same numbers.
- **Swap days** (one-time, this Mon–Sun week only, the plan itself stays the same):
  - Client: Train → ⋯ (next to History) → Swap day → today with a later day of this week.
  - Vimal / the coach: client profile → Plans → Workout ⋯ → Swap days this week → any two days from today.
  - Rules: not a past day, no logged workout on either day, a day is in one swap at a time, two rest days can't be
    swapped (a rest day with exercises counts as a workout). Undo until one of the days has a workout. The client
    can't undo the coach's swap ("By your coach").
  - Train shows "Swapped with Wed"; the client profile shows "Swapped this week only: Thu ↔ Fri"; adherence and
    "planned days" follow the swap. Activity log: "swapped workout days" / "undid a day swap". A coach swap tells the
    client (push "Your coach swapped two days").
  - Table `training_dayswap` (client, first, second, names, by). Endpoints `me/train/swaps/`,
    `clients/<id>/swaps/` (+ `<pk>/` DELETE = undo).
- **Exercise alternatives**: each exercise in a plan can have up to 4 alternative exercises from the library
  (`ProgramExercise.alternatives`, list of ids; not itself, no repeats). Builder exercise ⋯ → Alternatives; client
  plan edit row icon. Shown under the name as "Or: …". In the logger, Skip → "Coach's alternatives" → "Do X
  instead" (after a reason) replaces the exercise exactly like "Replace with another exercise", so history and the
  coach's view show "Skipped · Replaced by X".
