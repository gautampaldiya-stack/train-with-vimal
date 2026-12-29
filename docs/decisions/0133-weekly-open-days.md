# D-133 · Weekly check-in opens only on its day, for the admin's days; Forms and Logs show one date (2026-12-29)

## Problem (Probid, 29 Dec, client Anish)
1. Client profile → Forms said "Weekly check-in · Filled 23 Dec" (Wed, 6:05 pm) but Logs said "Week 1 · Sent Sun,
   27 Dec". Same check-in: since 30 Nov it could be filled any time, it is stored on its due date (Sunday), and Logs
   printed that due date after "Sent". The Forms row was a coach "Send now" copy of the weekly form: the normal
   check-in marked it filled but was never linked to it, so its page had no answers.
2. "Week 8" (20 Dec) then "Week 1" (27 Dec): week numbers count from the active plan's start; a new plan started.
3. Forms said "Every Sunday, 6:00 pm" for every client, whatever their own day.

## Decision
- **Open days (Probid: "Sunday ko fill kar sake and Monday ka din bas… fir next week ka show kare").** The weekly
  check-in can be filled only from its day for N days. After the last day the next one shows, locked ("Opens Sun,
  3 Jan"), and the server refuses it (400 "Your weekly check-in opens Sun, 3 Jan."). Not sent by then = Missed.
  Reminders 10 am / 2 pm / 7 pm on each open day. Replaces 30 Nov's "any time".
- **Admin option ("admin ko option do ki weekly kab open ho").** Settings → General → Weekly check-in: Opens on
  (day, default Sunday), From (hour, default 12:00 am), Open for (1–3 days, default 2 = Sunday and Monday).
  `GymSettings.weekly_weekday / weekly_open_time / weekly_open_days` (migration gym 0008), PATCH `settings/gym/`.
  A client's own day (Client profile → Forms → Send a form → When, an "Every week" schedule) still wins for that
  client; the open time and days are for everyone.
- A coach's "Send now" weekly copy follows the same days and is stored on the same due date.
- **One date everywhere (Probid: "mis match na ho dates, alag na batae").** Logs: "Sent Mon, 28 Dec, 9:10 am",
  plus "· for Sun, 27 Dec" only when sent on another day than the due date (old early ones). Forms: the same
  " · for Sun, 27 Dec" on the row and its page; client History the same. The check-in and its weight stay on the
  due date. "Opens …" words come from the server in the business time zone.
- **Send now link.** When a client sends a form the normal way, the coach's open copies of that form are marked
  filled and the newest is linked to the check-in, so Forms shows its answers. Migration checkins 0015 links the old
  ones (same client and form, sent up to 3 days before / 5 min after the filled time).
- **Week numbers (card answer: per plan, with a line).** Week 1 again with each new plan. An old week keeps the
  number of the plan it ran in (ended plans count for their days, `services.plan_on`). Coach Logs → Weekly draws
  "New plan from Mon, 21 Dec · <plan>" between the two plans' weeks (`new_plan` on the row).
- Forms weekly row / page and Logs card say the client's own day: "Every Sunday · filled Sunday or Monday".

## Code
`checkins/schedule.py` (rules, after_days, window_text, current: opens_at, opens_label, open), `checkins/views.py`
(create), `checkins/services.py` (plan_on, week_number, request link), `checkins/staff_logs.py` (sub, new_plan),
`checkins/client_forms.py` (weekly_slot, _for_week), `gym` model / serializer / view; app `cp_logs.dart`,
`checkins_model.dart`, `checkins_screen.dart`, `checkins_weekly.dart`, `home_screen.dart`, `settings_screen.dart`.
Tests `tests/test_weekly_window_dec29.py`, `tests/test_client_checkins.py`.
