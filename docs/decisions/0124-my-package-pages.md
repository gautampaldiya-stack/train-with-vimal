# D-124 · My package pages, food history by plan day, check-ins only while a plan runs

**Date:** 2026-12-19 · **Asked by:** Probid (video + list, 19 Dec; answers to the plan the same day)

## What
- **Client My package** is its own page (`/package`), not a long card on Profile. Sections: Current (week N of M,
  days left, bar), Upcoming (assigned, not started; "Preview" when shared), Past (newest first, 10 at a time, Show
  more). Profile / My account / More show one "My package" row that opens it. No money is ever shown to a client.
- **Package detail** (`/package/<id>`): status, plans in it (Workout plan, Meal plan → week by week), Supplements,
  Habits, Plan changes (was → now).
- **Workout week by week** (`/package/<id>/workout`): week chips (done tick, this-week dot). Each week: dates,
  "x of y workouts done", "Same as week N-1" or "N changes from week N-1" with the lines ("Mon: Bench press 3 × 10
  → 4 × 10", "Thu: Rest → Legs", added / removed). Every day as a row: Done / Missed / Today / Rest; tap opens its
  exercises (sets × reps, weight, rest, note) and what the client did (Done · 42 min · 18 sets, "on Wed" when done
  on another day); the client's tap opens that workout's page. Compare = the plan's own weeks, so it works for
  old packages too. A plan swapped mid-package shows "New plan: X" in that week.
- **Meal plan week by week** (`/package/<id>/meals`): week chips, "x of y meals logged", what the coach changed that
  week ("Lunch: Rice 150 g → 100 g", added / removed food or meal, time), then the meals (day chips when some
  weekdays have their own meals), options, foods with amounts and kcal. A finished week shows the plan as it was.
- **Meal changes record** (new `MealPlanWeek`): the nightly `roll_plans` keeps every running meal plan as its
  week begins (`before`); a coach's change (reflect flush) writes the plan after it (`data`); the change list =
  difference of the two. The meals page also records the week's start if the nightly run has not seen it. Changes
  from before this build were never stored: those weeks say "Changes were not recorded this week".
- **Upcoming plans always shown** (Probid 19 Dec, later the same day: "toggle ki need nahi, default hi hai"): a
  scheduled package's workout and meal pages open for the client before the start (look only; Train / Food still
  start on the start date). No coach switch (the first build's "Show to client before start" was removed before
  any deploy, so there is no field and no migration for it). A draft is never shown.
- **Every package stays** (Probid 19 Dec, AK 8): completed, ended early, expired or replaced packages always show in
  Past, with their plans week by week. Nothing is hidden after expiry.
- **Exercises**: every exercise row on a day opens the exercise page (About, History, Charts, Records; staff see
  the client's numbers). A done day lists "What you did": each exercise in the order done with its sets
  ("20 kg × 10, 20 kg × 8"); the done row opens the whole workout.
- **Week chips** start with the whole week before the one shown (never a cut chip); a tapped chip slides to the
  middle.
- **Train / Food** with no plan but one assigned for later: "Your plan starts Mon, 21 Dec" + "<package> is
  assigned. Your workouts / meals show here from Monday 21 Dec." (`me/train/` and `me/food/` → `plan_starts`).
- **Admin cards**: Up next and Past packages rows show an icon, name + status, weeks · dates · paid, the plans
  (icon + name) and one "View package" button: a wide drawer with tabs Workout · Meal plan · Check-ins (the
  package's weekly / daily check-ins from `clients/<id>/checkins/?range=custom&from=&to=`, each opening its answers).
- **Fewer words** (Probid 19 Dec): Home no plan = "No current plan" or "Your plan starts from <date>" + My package
  button; plan pages' sub = "3 months (13 weeks)"; no "Same as week N" / "No change" lines; a done day shows each
  exercise's sets under its plan line and one "Full workout" line; Food history averages without a card.
- **Staff**: the same week-by-week pages in a wide drawer (sheet on a phone) from client profile → Package: current
  card "Week by week" next to Workout / Meal plan, the builder of a scheduled / running package (buttons on top of
  "Plans in this package") and a past package (rows). `GET clients/<id>/packages/<pk>/detail|workout|meals/`.
- **Home**: a plan assigned for later says "Your plan starts Mon 21 Dec" (workout card title + Food card line) and
  has a "My package" button; also when a package is still on but its workout plan has ended, and for an up-next
  workout plan without a package. "Plan not assigned yet" only when nothing is assigned.
- **Food history**: each past day uses the meal plan the client had THAT day (also one that ended since), that
  weekday's meals and that plan's kcal target. A day of a plan with nothing logged shows "Nothing logged" only (no
  count, no kcal, no bar); kcal / macros only on days with food. Days after a plan ended with nothing logged are not
  listed. The day page puts every food under its meal (plan foods at the logged portion, swaps "in place of",
  extras / off-plan); "Other food" is only Other time and foods under a name that is no meal of that day.
- **Check-ins only while a plan runs**: daily and weekly check-in go out (form, Home card, reminders) only while a
  workout or meal plan is active, also when the coach turned them on. Package ended / stopped / expired = check-ins
  stop; the next plan's start turns them on by itself. Off stays off. The client profile switch keeps the coach's
  pick and says "Starts with her plan on Mon 21 Dec" / "On … · stops when the package ends".

## Why
Probid 19 Dec: clients must see past, current and future plans (exercises, meals, what changed each week, what
they did); a future plan must be seen before it starts so changes can be made first; "plan not assigned" was wrong
when a plan was assigned for later; food history listed meal foods again under Other food and hid unlogged days;
check-ins must stop when a package ends.

## Not done / open
- Plan expiry: keep showing ended plans in Train / Food or not (Probid's team to decide). My package already shows
  past packages.
- Train / Food pages still say "No plan is assigned to you yet" / "No meal plan yet" before a scheduled start
  (tracker AK 7).
