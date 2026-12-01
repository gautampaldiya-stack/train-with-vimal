# D-99 · The coach sees an exercise in a drawer; Edit exercise uses the builder's form

**Date:** 2026-12-01 · **Asked by:** Probid ("logs me exercise ka tab and uske page ki jaroorat nahi hai... hame vo
drawer me show karna hai.. and old wala aapne show karne waala se change kar dena", "Edit exercise... purane wala
dekhna... ache se new banao.. jo details create me late hai vo ho... edit me").

## Decision
- **No Logs → Exercises tab.** The sub-tab (M74) and its full-page exercise view for the coach are gone, and so is
  the API behind the list (`clients/<id>/workouts/exercises/`).
- **One exercise drawer** for the coach. It shows the same About · History · Charts · Records the client's app shows
  (one widget, `ExerciseDetailsBody`, used by the client's full page and by the coach's drawer). So the numbers
  always match.
  - **Client profile → Workout → tap an exercise.** This drawer replaces the old one. About starts with "In this plan":
    - Sets / Reps / Rest / Load / RPE / Tempo;
    - what changed for the client;
    - the superset;
    - the notes.
    It then shows the exercise (media, facts, instructions, muscles, form cues) and "Riya's numbers". Prev / next
    walk the day. The footer stays: Swap exercise · Edit for Riya.
  - **Logs → a workout → tap an exercise name.** The same drawer opens, without the plan block.
  - **Program builder → ⋯ → Exercise details.** There is no client here, so About only (read from the library),
    with "In this plan" on top. The builder's own footer stays.
  - A client's own how-to / form cues / YouTube link for the exercise show in About.
- **Edit exercise** (client profile → Edit for X → tap an exercise) is rebuilt with the program builder's form
  (`ExerciseSetsForm`, shared with "Edit sets and rest"). It shows:
  - a live line;
  - Sets and RPE steppers;
  - Reps with a hint;
  - rest on wheels (each set, warm-up, drop, one set's own rest);
  - the rest lock;
  - Tempo and Load;
  - for cardio, the heart-rate range, with its checks;
  - the note.
  On top sits the exercise card: picture, name, equipment, **Swap**, **Alternatives (n)**. Done checks Reps and BPM
  first.
- **Program builder: no modal** (Probid 1 Dec: "ye modal ki need kya hai"). "Edit sets and rest" (row tap, ⋯ menu,
  drawer footer) is now the same **Edit exercise** drawer: exercise card (picture, name, equipment, Alternatives),
  the same form, Previous / Next through the day, Done. The edits apply on Done as one change (Undo / Discard work
  as before).
