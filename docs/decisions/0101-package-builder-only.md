# D-101 · Plans change only in the package; packages start on a Monday

**Date:** 2026-12-02 · **Asked by:** Probid (points 2–6 and 8 of his 2 Dec message)

## What
- **Monday start.** A package starts on a Monday. With no package running, a new one starts on the next Monday
  (today when today is a Monday); the date picker only offers Mondays, from this week up to 3 months ahead. The server
  refuses any other day ("A package starts on a Monday."). A package that follows a running one still starts the day
  after it ends (a Monday, since packages are whole weeks).
- **Plans change only in the package builder.** The workout / meal plan / supplements / habits assign drawer is not
  opened from the client profile any more:
  - Package card → **Edit package** opens the builder in place (no modal). A scheduled package in Up next has
    **Edit** too. A past package keeps the small "Package details" modal (record only).
  - Workout / Meal plan / Supplements tabs: ⋯ → **Change in package** (was "Replace with another plan"); an empty
    slot's **Add to package** also opens the builder. Habits: no "Edit for X" button; ⋯ → Change in package.
  - The Plans tabs keep the current plan, Up next and the plan history.
- **Edit package (scheduled or running):** name, price, service type, payment, note and the plans can change. Length
  and start are read-only (end it and make a new one to change them). In a running package a changed plan starts
  **next Monday** (today when today is a Monday; Probid's answer, 2 Dec). Until then it waits in
  `ClientPackage.pending` (`{on, by, fields}`, migration 0005; the API adds `items` [{label, from, to}]) and the
  client stays on the current plan; the card shows "FROM MON 7 DEC: Meal plan A → B". The daily `packages.roll`
  makes the change that Monday: the old plan ends on Sunday (`end_reason` "replaced") and stays in plan history.
  Picking the current plan again removes the waiting change. A package that ends before next Monday can't change
  its plans (use the next package). In a scheduled package the plan is just swapped before it starts. At least one
  plan has to stay.
- **"Was X → now Y".** A running package keeps `changes` (`[{slot, label, from, to, on, by}]`, migration packages
  0004). The package card shows them under PLAN CHANGES; the History Journey shows "Workout changed in <package>".
- **Plan lists, not dropdowns.** Each plan slot is a list with a search box (about 240 px high), each row the
  plan's name and a line from `packages/options/` (`8 weeks · 4 days a week · Intermediate`, `2,060 kcal ·
  Eggetarian`, `3 supplements`, `8000 steps · Daily`). Habits pick many (checkboxes). The picked rows come first.
- **No "made from the plans … already had" info.** The (i) on converted packages is gone; migration 0004 clears that
  note text on the converted ones.
- **History tab:** "Plans over time" has a **Package** row on top (which package, from when to when; up next dashed,
  completed / ended early grey). Journey: package started / finished / ended early / plan changed.
- **Counting across a change.** Planned workouts over a period now count every plan the client was on then
  (`metrics.planned_days`), so changing the workout half way does not drop the old plan's days from the header
  "Workouts 13/18", adherence, Last 7 days, the trainer home % and the weekly check-in review.

## Open
- Point 7 (Progress tab body fat chart / cards) and point 1 (exercise view) wait for Probid.
