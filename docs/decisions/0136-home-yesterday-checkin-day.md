# D-136 · Home "Yesterday's check-in" → Fill now saves on yesterday, not today

**Date:** 2026-12-31 · **Asked by:** Probid ("home wale checkins card me fill yesterday ka kiya, save kiya to today me save hua")

## Cause
Home's row opens `/checkins/daily?from=home&day=<yesterday>`. `/checkins/daily` is a child of `/:section`, so
go_router also builds the page under it, `/checkins` (ClientCheckinsScreen), with the same query. That page got
only `from=home`, not `day`, and its `initState` ran after the daily page's: "from Home → open day" set the shared
`CheckinsController.pickedDay` back to null (today). The daily page's first load (day = yesterday) then saw the day
change and loaded again without a day, so the page showed today (Thu, 31 Dec) and "Send" saved today's check-in.
Reproduced on web 390 with a local backend (requests: `?day=2026-12-30`, then `?tab=weekly` with no day).

## What
- Router: `/checkins` also reads `?day=`, so the page under the daily page keeps the same day. The daily page
  stays on "Yesterday, Wed, 30 Dec" and sends `date: 2026-12-30` (checked in the DB, 390 and 1280).
- Home's today row (`/checkins/daily?from=home`, no day) still opens today.

## Not changed
Backend, API, boards, texts, the Home card itself.
