# D-105 · Client units everywhere (kg/lb, cm/in, L/fl oz)

**Date:** 2026-12-02 · **Asked by:** Probid ("units an preferences wala vapas show karvao ... us user ke pure app me,
jaha bhi ho charts and exercise, logs, workouts etc"; "Week starts on remove kar do"). Plan OK'd on 2 Dec.

## What the client sees
- More → **Units & preferences** row is back (phone menu and the web My account settings card). Sub line:
  "kg · cm · litres" / "lb · in · fl oz". The sheet has Weight (kg / lb), Height and measurements (cm / in),
  Water (litres / fl oz), a preview (your weight, height, water goal) and "Aman still sees your numbers in kg and cm".
- **Week starts on** is removed (Probid). Theme comes back to this sheet with the theme work.
- The chosen units apply to every screen of the client's own app: Home (weight / body comp summaries, water),
  Train (targets, set lines, PRs, best sets), workout logger and edit page (column header LB, typed in lb, steps of
  5 lb, bodyweight "+LB", Volume), exercise details (charts, records, rep table), training history, Progress (goal
  card, chart and axis, weekly review, compare, photos, measurements, log weight sheet), check-ins (forms, answers,
  history, weekly), Food / Water / habits (fl oz, 8 fl oz glass), setup / onboarding (fields, goal line, summary).
- Height in inches shows as "5 ft 7 in". lb always shows at most 1 decimal.

## How it works
- **Stored values never change unit:** the server keeps kg, cm and ml. Only display and input convert.
- Weights are now stored with **2 decimals** (`WeightLog`, `PhotoSet`, client start / current / target weight;
  migrations `checkins 0013`, `clients 0014`) so a weight typed in lb reads back the same (150 lb → 68.04 kg →
  150 lb).
- App: `lib/app/units.dart` (`U`): `wOf/kgOf`, `lenOf/cmOf`, `waterOf/mlOf`, formatters `wt`, `wNum`, `wFixed`,
  `wDelta`, `length`, `height`, `waterText`. Staff always get kg / cm / L, so shared widgets stay kg on coach screens.
- Check-in questions with a number in kg / cm (or a coach-set lb / in) are shown in the client's unit; answers are
  converted back to the question's unit before sending, metrics are sent in kg / cm.
- Setup fields without an admin unit are asked in the client's unit; an admin-set unit (lb / in) still wins.
- Server: `apps/common/units.py` holds the reader's units in a ContextVar, set by `SessionJWTAuthentication` and
  reset by `RequestContextMiddleware` around every request. Text the server writes for a client (My activity,
  History, account stats, check-in review, progress lines, PB pushes) uses it; background jobs wrap the work in
  `units.viewing(client)`. Text stored for staff (activity log, coach notices) stays kg.

## Not changed
- Trainer and admin screens: always kg / cm / L.
- The coach's plan numbers are stored in kg; the client never edits the plan.
