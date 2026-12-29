# D-134 · The rest timer runs on its own (paused workout clock, Log / Edit workout page too)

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

## Part 2 · Log / Edit workout page (Probid 29 Dec, same day)
Probid: "Log for Monday" (Remaining) showed no countdown after a tick, "jaise normal start workout wale karte, pura
waise hi... timer to aana hi chahiye sabhi me". The page had no timer on purpose since 5 Dec (only the rest line).
- Log workout and Edit workout (`workout_edit.dart`): ticking a set (not the last one) starts that set's rest
  (its rest line, e.g. 2:00) with the SAME rest sheet as the live logger: ring, −15 / Pause / +15, Edit (opens the
  set's rest box), Reset, Skip, Next up card. X / outside hides it; the rest line becomes the running blue bar
  (tap = sheet again). Unticking the set, removing it or leaving the page stops it. Ends with the bell + "Rest is
  over" toast, buzz at 3-2-1. A set with no rest line (swiped "No rest", or an old workout with no rest saved) has no timer.
- The sheet is one shared widget now (`RestTimerView`, `RestNextCard`, `RestRing` in `logger_menus.dart`); the
  live logger uses it too, so both look the same.
- Page only: no phone notification / lock-screen timer for this page (the live logger keeps those).

## Not changed
Backend, API, boards, texts.
