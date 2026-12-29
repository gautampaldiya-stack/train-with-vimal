# D-134 · The rest timer runs on its own, even when the workout clock is paused

**Date:** 2026-12-29 · **Asked by:** Probid (Android: "set pura karta hoon to rest ka countdown nahi chalta")

## Cause
`WorkoutController._second()` (app `workout_model.dart`) counted the rest only inside `if (!paused)`. When the
workout clock was paused (title ⋯ → Pause timer, Train banner ⋯ → Pause, or a pause saved on the server), a ticked
set opened the rest sheet at 2:00 and it never moved, while its own Pause button showed "running". On resume it
jumped, because the rest's end time had kept going. Reproduced on web 390 with a local backend.

## What
- The rest has its own Pause (rest sheet, notification). It now counts down whatever the workout clock does; only
  a hold (timed set) still waits for the workout clock.
- Ticking a set while the workout clock is paused starts the workout clock again (the client is training).
  "Hold done" ticks (quiet) do not change it.

## Not changed
Backend, API, boards, texts.
