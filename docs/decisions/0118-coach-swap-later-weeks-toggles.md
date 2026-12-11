# D-118 · Coach: swap days of a later week, confirm on the "What <client> sees" toggles, water in ml or L

**Date:** 2026-12-11 · **Asked by:** Probid.

## Swap days (client profile → Package → Workout → plan ⋯ → Swap days)
- Vimal / the coach can swap two days of **this week or a later week**, up to 8 weeks ahead
  (`swaps.WEEKS_AHEAD`). ‹ › on top of the sheet picks the week ("This week", "Next week", "In 3 weeks" + dates).
- Both days are in the same week; the swap is only for that week, the plan stays the same (as in D-96). A week
  with no plan yet answers "There is no plan in that week yet."
- The sheet shows what will happen before Swap is pressed: two boxes **FIRST DAY** and **SWAP WITH**, each with
  the date, "Now: <workout>" and "After swap: <workout>". Under them a step line ("Step 1 · Tap the first day",
  "Step 2 · Tap the day to swap it with"). The picked rows say "first day" / "swaps with Mon". Tapping a third day
  changes the second one; the first stays.
- Staff see all seven days (a passed day is shown greyed with "passed").
- The client's own sheet is unchanged: today with a later day of this week.
- API: `GET clients/<id>/swaps/?week=<date>`; the answer has `days`, `week`, `weeks_ahead`. POST / DELETE answer
  with that week. The client's notification says "This week" or "Week of 14 Dec".

## "Carry to later weeks" (plan editor), explained, not changed
ON: a change to a day is copied to the same weekday of every later week. OFF: only the week being edited changes.

## Import from a plan (plan editor)
The plan list shows **This client's plans** first (current, up next, past; "as in the library", "edited for this
client" or "made for this client from <master>", weeks and dates), then **Library**, with archived plans too.

## This week card
While it loads: the card head and arrows stay, a small spinner, "Loading <first name>'s week…" and seven skeleton
rows. On an error: the message with "Try again".

## "What <client> sees" toggles (client profile → Overview)
- Every on / off asks first ("Turn off Daily check-in for Riya?"). The "Follow plan" link is gone.
- **A new client starts with Daily check-in and Weekly check-in OFF** (`create_client`). Existing clients are not
  touched (Probid picked "only new clients"); a row with no value still follows the plan as before.
- Water target modal: **Millilitres (ml) / Litres (L)** switch; litres in 0.25 L steps; saved in ml.

## Checked
Backend tests (test_day_swaps_q3.py: later week swap and its rules; test_client_toggles_m72.py: new client starts
off), full suite, analyze clean, browser as admin at 1366. Not checked on phone width.
