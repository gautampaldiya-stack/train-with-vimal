# D-131 · Client profile Logs + Forms follow the daily form clients fill now (2026-12-23)

## Problem (Probid's video, 23 Dec)
1. Client profile → Logs → Daily check-ins always showed the first default form's fields (Sleep, Energy, Mood,
   Hunger, Steps, Note). Probid had replaced it with "Yesterday's Daily check-in" (How was your day, Did you eat,
   Yesterday's Steps, Digestion, Water intake), so new answers showed as blanks, while the inbox / Activity were right.
2. Logs → Weekly check-ins did not show the weekly sent today (Wed). A weekly check-in is stored on its due date
   (schedule.py), so one sent early for the coming Sunday has a date after today; the table only read up to today
   and keyed rows by plain Sundays.
3. Client profile → Forms listed only the weekly check-in, never the daily one.

## Decision
- Daily table columns = the top questions of the live daily form (`library.live_form("daily")`), in its order.
  Follow-ups (`show_if`), photos and body measurements are not columns. Each row has `cells` {question id: text}
  and `answers` (every answer, follow-ups too) for the drawer. A day sent on an older daily form fills a column
  with the same question, the same words, or the same progress tag; the drawer always shows all its answers.
  The old fields (sleep, energy…) stay in the API for Compare / older screens.
- Weekly table = one row per the client's own due date (schedule.slot / due_for), like the client's Check-ins
  page, up to the due date open now, so an early one shows at once. Missed = window (due + OPEN_DAYS) closed.
- Forms tab lists "daily" (kind `daily`, Recurring, "Every day · same as master"). Its card shows the questions and
  "Open answers in Logs"; no Edit / ⋯ actions, because one daily form serves every client (change it in
  Forms & check-ins). A per-client copy of it is refused by the API.
- Scale answers read "4 of 10" on 1–10 scales (was always "of 5").

## Code
backend `apps/checkins/staff_logs.py` (daily_columns, _cells, weekly_rows), `client_forms.py` (rows / _resolve /
detail / editable_copy, scale text); app `cp_logs.dart`, `cp_logs_detail.dart`, `cp_forms.dart`.
Tests `tests/test_logs_live_forms_dec23.py`. No migration.
