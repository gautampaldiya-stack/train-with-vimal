# D-128 · Follow-ups on a low rating and on a picked option, Steps question from the Steps habit

**Date:** 2026-12-23 · **Asked by:** Probid (voice note + list "Weekly Check-in aur Live Activities forms", and the
daily check-in Steps question with no Steps tag)

## What
- **Rating reason.** A Scale question (1–5, 1–10, 0–10) can "Ask why when the rating is low": the coach picks the
  cut-off ("Ask when the answer is below 8") and the question(s) asked. Turning it on adds a required Short answer
  "Why is it below 80%?" (the % follows the cut-off and the top number until the coach changes the words).
  The rule is **below** the cut-off: with 8, a 8 asks nothing, 7 and less ask (Probid's default).
- **Option detail.** Single and multiple choice: "Ask more when an option is picked" → Add question → pick the
  option → its own question (any type but Yes / No), e.g. Meditation → "How many minutes, and when?", Water → "How
  many ml?". Optional by default; the coach can turn Required on per question ("Counts only when it shows").
- **Inline, no popup.** On the client (daily, weekly, coach forms, the builder preview) a follow-up sits inside its
  question's card, right under the answer, with an accent line on the left and Required / Optional; it fades in as
  soon as the answer asks it. Yes / No follow-ups now show the same way (before: a card of their own under it).
  Coach forms (one question a step): the follow-up is on the same step; Next and Send wait for a required one.
- **Required = blocks sending.** The app's Send / Next and the server both refuse a missing required follow-up
  that shows; a follow-up that no longer shows (rating raised, option unticked) is not saved.
- **Steps tag.** Number questions get the Progress tag **Steps** (whole number, typed). Daily: the box starts with
  that day's steps from the client's Steps habit (client can correct it); sending saves the same number to the
  Steps habit, so Habits, Today and the check-in show one number. No Steps habit: the answer stays in the check-in
  and the weekly review / weekly Steps question use the average of the daily answers. Weekly: the box starts with
  the week's steps a day.

## How (data)
- `Question.settings.show_if` takes three shapes: `{"uid", "is": "yes" | "no"}` (M76), `{"uid", "below": n}` and
  `{"uid", "has": option}`; `settings.uid` is now kept on Yes / No, Number, Scale, Single and Multiple questions.
  Server: `checkins.services.follow_matches` + `visible_questions` (also onboarding); app:
  `core/data/follow_up.dart followShows`, `shownQs`, `kidsIn`, `topQs`.
- Builder: the question editor holds a question's follow-ups (Yes / No branches, rating reason, per-option lists)
  and saves them with it; the list does not number or count them: the question's card shows "N follow-ups", which opens them inside the card as an accordion (Probid 23 Dec), each with "Shows when …"; deleting
  the question deletes them; Duplicate drops `uid` so a copy holds none.
- Steps: `services.steps_habit / steps_on / save_steps`; `review.week_steps` (habit, else daily answers);
  `me/checkins/` weekly `steps_avg`. No migration.

## Not changed
Everything else in the forms (Probid: "baaki sab theek hai").
- Steps never has − / + (Probid 23 Dec): the Add steps sheet is one number box, the builder hides "Stepper − / +" for the Steps tag.
