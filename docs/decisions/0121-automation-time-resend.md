# D-121 · A scheduled automation sends again when its time moves, and a late poll still sends

Date: 2026-12-14 · Asked by Probid (Vimal's video: "Once, 14 Dec, 2:10 pm, 1 picked person, Push + In-app" did not arrive)

## Cause
Every day / Every week / On a date runs were kept to one per person per day by the key `date:<day>` (`day:`, `week:`).
When the time of the same automation was changed on the same day (2:09 → 2:10 for a test), a run already on that
key blocked the new one, so nothing was sent. A poll that was late or missed (worker restart, deploy) also lost the
message, because only the 5 minutes after the set time counted.

## Now
- The key holds the set time too: `date:2026-12-14:14:10`. Moving the time sends again at the new time; the same
  time still sends once.
- Any poll in the hour after the set time sends (still once). Polls run every 5 minutes, so it normally arrives
  within 5 minutes of the set time.
- Package / plan / birthday and the slow scans are unchanged.

## Tests
`tests/test_automation_schedule_d121.py`. Also made two date-dependent tests steady (package dates on a seeded
client; the weekly check-in board numbers on Mon–Wed).

## Lists show a save at once
Probid (14 Dec): "save karte hai automation but bahar list me reflect nahi hota". A page opened from a list
(`/automations/<id>`, `/programs/<id>`, `/clients/<id>` …) sits on top of the list page, which stayed alive with its old
data. `ReloadOnReturn` (app/lib/app/router.dart) builds the section page fresh when you come back to it from a deeper
page, so every list (automations, programs, meal plans, exercises, forms, clients, trainers, check-ins, client pages)
loads again. Checked in the browser: rename + save an automation, back to the list, the new name shows.
