# D-112 · Data fresh everywhere, offline badge, "not saved" with Retry, food Replace, no meal lock, start splash

**Date:** 2026-12-07 · **Asked by:** Probid ("state achhe se manage ho", offline logging, splash).

## Problem Probid hit
Food logged → toast said "logged", but the server never got it, and refresh did not help. Causes found:
1. `ReadCache.read` returned sembast's read-only maps. A page opened from the cache (offline, or before the first
   load) changed them for the instant update and threw `Bad state: read only`; the error was swallowed, the toast had
   already said "logged", and the write never reached the outbox.
2. The outbox sent strictly in order and retried a 5xx / 401 forever: one stuck write blocked every later one, and
   Food kept the old day while anything was "pending". Refusals after the page moved on were only a short toast.
3. Home / Loader dropped a reload asked while a load was running, so Home could keep the older answer.

## Now
- **Cache copies** are changeable (`jsonDecode(jsonEncode(v))`).
- **Outbox** (`core/offline/outbox.dart`): a 5xx is tried 4 times (10 s, 20 s, 40 s … back-off, at once when the
  net comes back or the app comes to the front), then the write becomes **not saved**. A refusal for a page still
  waiting is shown by that page (not kept); a refusal of a write saved earlier is kept as not saved. Not-saved writes
  never block the queue. `waiting` / `failed` lists, `retry`, `retryAll`, `discard`; each item has a plain label
  ("Food added", "Meal logged", "Workout", "Check-in" …), its day and the page to open.
- **Sync bar** (`core/widgets/sync_bar.dart`, client only, above the tabs / at the bottom of the web panel):
  "Saved offline · N changes · today, yesterday · syncs when you are online" (Try now), "Syncing N changes…",
  or red "N changes not saved" with Details (sheet: each write, its day, the server's message, Retry / Discard) and
  Retry. A write that becomes not saved also shows a toast with Retry and a **phone notification** ("Food added not
  saved … Open the app and tap Retry", tap opens its page). A write that could not go shows "Saved offline" instead
  of only the page's own "logged".
- **Saved offline badge**: meal cards with a waiting write, food log rows added offline (Food shows them in their
  meal and in the ring from the outbox until the server has them; a delete that waits hides the row).
- **Fresh data everywhere** (`core/live/fresh.dart`): any successful write (API client or outbox), the server's
  `data_changed` / `plan_updated` / `checkin_reviewed` / `session_booked`, a discard and the app coming back to the
  front ping one stream; Home, Food, Progress, Habits, Check-ins, Train and More reload once things settle (350 ms).
  A reload asked during a load runs once more after it (Home, Habits, Train, Loader).
- **Server**: `reflect.client_wrote` (end of every client write under `/api/v1/me/`): `data_changed` {kinds} to the
  client's own devices, `client_changed` {client, kinds} to their trainer and the admins (staff client profile
  reloads). Reads, refused writes and staff writes send nothing.
- **No meal lock**: "Opens at 4:30 pm" removed everywhere (`check_meal_open`, `meal_opens_at`, `opens_at`,
  `MEAL_OPEN_BEFORE_MINUTES`). Any meal can be logged, skipped or added to at any time.
- **Replace** (food sheet → "Replace with another food", was "Had something else"): opens Log food for that meal
  with "Replacing Oats · it will be skipped"; the first food added carries `replaces=<meal item>` and the server
  skips the planned food and logs the new one in one transaction (`services.replace_food`, `swapped_from` = the old
  name, a "replaced …" row in the meal changes). The card shows "Replaced with Apple" under the skipped food, the log
  row "instead of Oats". Skip stays as it was.
- **Start splash** (`core/widgets/start_splash.dart`): after the phone's own splash, the logo with a small loading
  ring and "Your coaching, every day · Train · Eat · Track" for ~1.1 s while the first page loads, then a 0.4 s fade.

## Not done / later
- Week bars and Home numbers count an offline food only after it syncs (the Food ring counts it at once).
- Web shows no phone notification (browsers): the bar + toast carry it.
- Splash text can be changed any time (Probid to confirm the words).
