# D-106 · Book session on the client profile; client web pages in two widths

**Date:** 2026-12-02 · **Asked by:** Probid ("session create karne ka btn client profile me do, coach and admin ke
liye"; on the Compare weeks screenshot: "full page me itna width kyu ... baki pages jesa raho ... web me bhi thoda
acha karo"). Both plans OK'd on 2 Dec.

## Book session (client profile, coach + admin)
- Overview → Coaching card: the Next session row is always there: "Next session · <kind>" with day, time and trainer,
  or "No session booked · Book one with <first name> here". On the right: **Book session** (phone: **Book**).
- ⋯ menu: **Book a session**.
- Both open the Calendar's **New session** drawer (`showSessionForm`, via `bookSessionFor`) with the client picked;
  sub line "Book a session with <first name>". The admin's form also has that client's trainer picked (can be
  changed); the trainer's list is loaded first (`CalendarController.loadTrainers`). Live clash / working-hours check,
  type, day, time, length, place / call link, note, Tell the client: all as in Calendar.
- Saved: toast "Session booked · <first> · <when>" with **Undo** (cancels it quietly), and the profile reloads so
  Next session shows it at once. A trainer can book only their own clients (server rule, unchanged), the admin any.
- No board has this button; it follows the Calendar drawer and the card's row style.

## Client web widths
- Two widths only (`caWideW` 1080, `caNarrowW` 760 in `core/widgets/client.dart`), always centred:
  - Main pages (Today, Training, Nutrition, Habits, Progress, Check-ins, Library, My account, About): up to 1080,
    two columns where they had them.
  - Pages opened from them: All history (now one column, summary on top like the phone), Compare weeks, Body
    measurements, Progress photos, Compare, Workout / Food / Check-in history, workout detail, Water, Exercise page,
    daily / weekly check-in and form pages, Privacy, My profile: up to 760, one column.
- One header on those pages: the grey "‹ Back" link and the title on the column's left (`PxBack`; the blue chip of
  the history pages is gone). A page header narrower than its column now sits on the left (Habits title was
  centred).
- Compare weeks on the web: ‹ week ▾ › on one row, so the Week A / B cards are short. Body measurements columns are
  wider on the web so "11.2 · 11.4 in" and SINCE START fit.
- Phone (under 600) is unchanged.
