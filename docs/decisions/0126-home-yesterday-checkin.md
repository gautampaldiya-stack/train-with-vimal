# D-126 · Home shows yesterday's unsent daily check-in

**Date:** 2026-12-22 · **Asked by:** Probid ("home checkins me agar past (yesterday ka baki ho to show kare) fill ka")

## What
- A daily check-in stays open until the end of the next day (`DAILY_OPEN_DAYS = 1`). While yesterday's is not sent,
  the Home Check-ins card shows an extra row above today's: **Yesterday's check-in** · *Open until tonight · N
  questions* · **Fill now**. Tap opens yesterday's form (`/checkins/daily?from=home&day=yyyy-MM-dd`).
- The row goes once it is sent. Never for a day before the client's start (`client_start`), and only while the
  daily check-in is on for the client (same as today's row).
- It counts in the card's "N to fill" and brings the card back on top even when it was removed in Edit home.
- Today's row is unchanged (E45 still holds: the Check-ins page opens on today by default).

## How
- `me/home/` → `checkin_today.yesterday = {date, questions}` or null (`apps/activity/dashboard.py`).
- App: `HomeData.checkin.pendingYesterday`; `ClientCheckinsScreen(day:)` sets the picked day.
- Test: `tests/test_client_checkins.py::test_home_shows_yesterdays_unsent_daily_as_its_own_row`,
  `test_home_yesterday_row_not_before_the_client_start`.
