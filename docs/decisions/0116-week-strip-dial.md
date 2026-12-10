# D-116 · Week strip as a dial on the phone (Home, Food, Train)

**Date:** 2026-12-10 · **Asked by:** Probid.

## Rule
- Phone (below 600 width) week strip on **Home, Food and Train (Layout 1)** is no longer a card: no white box, no
  border, no left / right margin. It runs from one screen edge to the other on the page itself, still one
  horizontal row (Food and Train still swipe to last week).
- "Like a dial": the picked day sits in a dark round (bigger number), the real today reads TODAY and keeps a brand
  ring when another day is picked, and **both ends of the row fade out softly** (left and right).
- Under the date: green tick = done, small dot otherwise (brand colour for today).
- Home: the strip sits right under the hero now (it used to float over the hero's edge as a card).
- Web / tablet strips are unchanged (cards).
- Later the same day: a **white band** sits behind the days, edge to edge, with a thin line above and below.
- Train (both layouts): the line under "Train" is **only the workout plan's name**, no "week 7 of 8".
- Train Layout 1 day card head: bigger title, the numbers as small white tags (min / exercises / sets) and a quiet
  "You need …" line.
- The third theme option is called **"System"** everywhere (client, trainer, admin); saved value `system`.
- Then: **no line above or below** the strip, **less white** (a light glow, 65%), and the white melts away at the
  left and right end together with the days.
- Final ground (Probid 10 Dec): a white glow at 90% that is a little taller than the row and melts away at the
  top, the bottom and both ends, so it never looks like a strip cut out of the page.
- Train with no plan: the strip is only this week (nothing in last week to swipe to).

## Home (same day)
- The running illustration in the hero is bigger (156 × 141).
- Scrolling up, the blue hero turns into an **app bar** that stays on top (blue, "Hey Riya", the date, the bell);
  scrolling back down the hero is as before. The status bar stays light.
- A day with no plan in the workout card: no grey ground; a round calendar with "Starts Mon, 14 Dec" /
  "Your plan begins with <package>" or "Your plan is on its way".
- Later: the hero is **lower** and says only the date, the bell and a **greeting for the time of day** ("Good
  morning / afternoon / evening, <name>"). No workout name, no "x of y workouts done", no "Week 7 of 8". The runner
  stands on the hero's bottom edge (cut at the feet), its head up at the bell's line. The no-plan card has no date.
- Dial ground, final: nearly solid white (92%), rounded, soft only at its edge (a blur that follows the corners).
- Train Layout 1 with no plan: no message card; skeletons of the day card and three exercise rows, the words
  ("No workout plan yet" + a line) written on the day card.
- Dial ground, really final: a straight white band edge to edge (no round corners, no line); left and right it
  melts away, top and bottom only the last 8% is soft.
- Train Layout 1 no plan: the words sit in their own place above the skeleton, centred (round dumbbell icon, title, line);
  the skeleton itself is unchanged.
- Food "This week" bars: rounded blocks (radius 9) instead of thin pills, logged days in the brand colour (soft,
  full when picked, amber over target), today's empty track with a brand edge, chart a little taller.

## Code
- `app/lib/core/widgets/week_dial.dart`: `WeekDial` + `DialDay`, used by `home_screen` (`_dial`), `food_screen`
  (`_dial`), `train_screen` (`_dial`, Layout 1). The old card strips stay for web.

## Not the canvas
- The boards still draw the strip as a card; this is Probid's later word and wins.
