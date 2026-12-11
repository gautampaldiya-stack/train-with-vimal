# D-115 · Phone Train page as a week list (design B)

> Changed on 2026-12-11 (D-117): the open day card has **no brand border** any more; it is lifted by a shadow only.

**Date:** 2026-12-09 · **Asked by:** Probid. He asked for 2-3 new designs of the Train page, picked design B
("Week list"), then asked for changes on the real screen.

## Rule
- Phone (below 600 width) Train page: one line "This week · N of M workouts done" + "K remaining" with a bar that has
  one piece per planned workout, then **one row per date** of this week (Mon to Sun).
- A row shows the date, the workout and one line of what happened: Done, Missed (warm colour, **Start as today**),
  "No workout · Done on Wed" (its workout moved), "In Remaining", or the plan. Rest days in a run share one slim
  line ("Fri–Sun · Rest days").
- **Tapping a day opens its card** in place (today is open at first): exercises (tap → exercise details), coach
  note as "Aman: …", and the same buttons as before (Start today / Continue workout / Edit workout, Log for <day> +
  Start as today, Log this workout). The card grows softly and the page glides to it.
- The open card is **white with the brand colour edge, not black** (Probid: remove the black). "Rate it" is a plain
  line ("How hard was it? Tell Aman · Rate it ›"), **not a card**. A finished card says "28 min · 9 of 12 sets
  done"; another day's workout adds a green line "Thursday's workout, done today".
- **The earlier layout stays in the code** (week strip + day card + coach note + exercise blocks): Probid wants to be
  able to go back if clients do not like the list. Switch: `_weekListLayout` in `train_screen.dart`.
- Web / tablet (600 and wider) is unchanged.
- **No left / right margin** (Probid 9 Dec, later the same day): rows and the open card run edge to edge with
  square corners; the open card keeps the brand line on top and bottom. Switch: `_weekListEdge` (false = the
  rounded rows with side margin).
- **"Log for <day>" removed** (Probid 9 Dec): a missed day that can be done today shows only **Start as today**
  (old card: Back to today + Start as today). "Log this workout" stays only on a past day that cannot be started
  today.
- **Layout 1 / Layout 2** (Probid 9 Dec): ⋮ (vertical dots) next to History on the phone opens a menu: Layout 1 =
  the earlier week strip and cards, Layout 2 = the week list (default). The pick is kept **on this phone only**
  (shared_preferences `train_layout`), nothing in the database.
- **The day's main button is small and on the right** (Start today / Continue workout / Edit workout / Start as
  today / Log this workout).
- **Fold animation** (Layout 2): tapping another day folds the open card back into its row while the tapped row
  unfolds into its card, both together (340 ms), then the page glides to the card.
- **10 Dec (Probid):** rest days are NOT grouped: Fri, Sat, Sun each have their own row ("Rest day"). The **margin
  and the border are back** (`_weekListEdge` = false: rounded rows, bordered card inside the page margin). The
  fold takes 420 ms and the opening card shows soft lines the size of its exercises while its details load (no
  spinner), so it opens in one motion.
- **10 Dec, later (Probid):** the row itself expands. A date is ONE box (`_daySlot`): closed it is the row; open,
  the same row gets the brand edge and the workout unfolds under it inside the same border (no cut card, no ghost
  of the other state, no placeholder lines). Details of a day already seen are shown at once and refreshed.
- The ⋮ layout menu is a **small dropdown under the button, not a sheet**, on the phone too
  (`showAppMenu(..., sheetOnPhone: false)`).
- **No plan** (Probid 10 Dec): Layout 2 shows one card "No workout plan yet" (coach has not given a plan), never a
  list of empty days and no "N of M workouts done" line. The **Remaining** button is off without a plan (phone
  bar: greyed; web: hidden).
  Final look (same day): Layout 2 = three plain placeholder rows that fade away, nothing drawn in them, the first
  says "No plan is assigned to you yet". Layout 1 (and web) = the soft card with the round icon, no border, white
  at 50%, its edge melting into the page.
  Then: the Layout 2 rows carry skeleton lines (100 / 80 / 55 / 30%), the first with its skeleton very faint
  behind the words.

## API
- `GET me/train/` adds `this_week` {planned, done, remaining, days}. Each day (from `week_status`) now also has
  `program_day`, `exercises`, `sets`, `duration_seconds`, `sets_done`, `sets_planned`, `can_start`
  (Start as today allowed: this week, missed or upcoming, nothing finished today, nothing running).
- The staff `clients/<id>/train/week/` carries the same extra day fields.

## Not built
- Designs A (Focus) and C (Ring and tabs) were only shown as designs.
- The "no cards, no side margin" trial of the old layout was shown as screenshots and not kept.
