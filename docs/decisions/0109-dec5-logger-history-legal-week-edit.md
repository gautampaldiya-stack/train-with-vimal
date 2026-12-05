# D-109 · Logger without sheets, history pages, legal pages, this-week edit, package automations

**Date:** 2026-12-05 · **Asked by:** Probid (list of 5 Dec, items 1–8; then "baki kaam bache vo bhi karo").

## Logger (client)
- **Rest timer inline (1):** tapping a set's rest line opens a panel right under that set (no sheet). Running:
  −15 / Pause-Resume / +15 / Skip. Not running: stepper, "Use exercise rest", Start now, Save. Same inline panel on
  the Edit / Log workout page (No rest / Save). The set menu "Rest timer for this set" opens the same panel.
- **Keypad (5):** no + / − keys; side column = Hide + tall NEXT. One tap on a cell = cursor at the end; a second
  tap on the same cell within 400 ms = select all. New backspace icon (`AppIcons.backspace`).
- **RPE removed (6):** no RPE in the set menu or keypad.
- **Reorder without a sheet (7):** ⋯ → Reorder turns the list into drag rows (groups, and exercises inside a group)
  with Cancel / Done. Exercise ⋯ → Reorder sets = drag the sets of that exercise (`moveSet`, rest / hold stay on
  their own sets).

## Edit window (8)
- A client can edit or log any past day of the **current week** (Monday start). On a Monday the window is only
  yesterday (last Sunday). Server: `training.services.edit_window_start()` = today − max(weekday, 1); edit, log
  missed day and delete use it. App: `editWindowStart` / `editablePastDay` in train_model.dart.
- Every set keeps the day it was entered or changed: `SetLog.logged_on` (migration training 0018). History and the
  coach log show "Added Thu 4 Dec" when it is later than the workout day.

## History pages (2)
- Progress → All history: workout → `/train/history/<id>`, meals → `/food/history/<date>`, check-in →
  `/checkins/history/<id>?tab=` (new `CheckinDetailScreen`, Newer / Older), all with `from=progress` so back
  returns to All history. Others still use the sheet. Check-in history cards open the same page.

## Privacy / Terms + theme (3)
- Privacy policy and Terms are full pages (`/more/policy`, `/more/terms`, public `/legal/<kind>` from login).
  Text is stored on GymSettings (migration gym 0006) and edited by the admin in Settings → General → Legal pages
  (Write / Preview drawer; "## " heading, "- " bullet). API `GET /legal/<kind>/` (anyone), `PUT` (admin).
- Theme Light / Dark / Like my phone sits on the More page for client, trainer and admin.

## Check-in (4)
- Choice chips no longer stretch; sleep hours single choice is a grid. The question card header shows only
  Required / Optional, never the picked answer.

## Remaining work done the same day
- Exercise form: GIF URL + Credit fields (tracker 71a).
- Admin Settings → Regional: "Week starts on" removed (weeks always Mon–Sun).
- Automations: **Package starts** (N days before the start, 0 = on the day) and **Package ends** (N days before
  the last day) run on the client's package dates (ClientPackage, state on). Renewal reminder starter and the
  Packages message group show again. Migration automations 0003 (choices only).

## Deploy
`migrate` runs by itself: training 0018, gym 0006, automations 0003.

## Changed the same evening (Probid's comments on the screenshots + Strong screenshots)
- Rest on the phone: tapping a set's rest line turns that line into a blue-edged time box (time selected) and the
  keypad types it from the right ("45" = 0:45, "130" = 1:30); NEXT / hide closes it. No panel. A running rest
  still opens its −15 / Pause / +15 / Skip panel. Web and the Edit / Log page keep the small inline panel.
- Keypad: Hide on top, NEXT one key high at the bottom.
- Reorder: long-press an exercise name → the logger folds to the names, the pressed one follows the finger inside
  its group, letting go saves (toast "Order saved"). "Reorder sets" removed. The group "Reorder" link stays.
- ADD EXERCISES sits at the bottom of the page (room above it), no line under the last exercise.
- Check-in page: white page (bar too), no Newer / Older, no summary cells; answers as flat rows, question left,
  answer right, lines between, no card box. ADD EXERCISES has no fill even on hover / press.
