# D-125 · Phone home-screen widgets (tracker AJ 2 + 3) — PLAN, waiting for Probid's OK

**Date:** 2026-12-20 · **Asked by:** Probid ("Hame widgets banane hai phones ke liye") · **Status:** board OK (21 Dec); backend + app + Android built 21 Dec (phone test open); iPhone next

## Who gets widgets
- **Clients only** (Android + iPhone). Trainer / admin: no widget for now (they work on the full app or web).
- Web has no home-screen widgets.
- Not signed in, or signed in as staff: the widget shows the TWV logo + "Sign in to see your day" (tap = app).

## The 4 widgets (Food added by Probid 21 Dec)

| # | Widget | Size (Android cells / iPhone) | Shows | Tap |
|---|---|---|---|---|
| 1 | **Today** | 4×2, can grow to 4×3 / iPhone medium + large | Day + date ("Sun 20 Dec"), today's workout (name, "6 exercises", or Done ✓ / Rest day / Missed), next meal not logged yet (name, time, kcal), water (1.5 of 3 L + bar), check-in if due ("Daily check-in · due today") | Each row opens its page: Train on that day, Food, Water sheet, Check-in |
| 2 | **Water** | 2×2 / iPhone small | Ring with litres of target, **Log water** button (Probid 21 Dec: not +250 ml) | Opens the **Log water popup**, same as the app's sheet: Water · today, Target 3 L · set by your coach, ml / L, − / total / +, "1 L to go · 4 glasses more", Cancel / Save. Android: a small popup over the home screen, the full app does not open. iPhone: widgets cannot show a popup, so it opens the app on that sheet |
| 3 | **Workout** | 4×2 default, 2×2 when shrunk / iPhone medium + small | Today's workout name, kind · ~min, exercises · sets (in progress: "9 of 22 sets done" + bar), last time, up to 6 exercises with sets × reps or sets done ("4/4 sets" green tick, "1/3 sets" part ring in the brand colour; more = "+N more"); or "Rest day" / "Done ✓" / "Your plan starts <date>"; **Start** / **Continue** button (Probid 25 Dec: more detail) | Start opens the logger on today's workout |
| 4 | **Food** | 4×2 / iPhone medium (small = only the calories ring) | Today's calories ring (eaten of target, plan food blue, off-plan amber, like the Food page), Protein · Carbs · Fat left, next meal not logged yet (name, time, kcal, foods), **Mark as eaten** button | Mark as eaten opens the app on that meal's "Mark as eaten" sheet (with / without photo); rest of the widget opens Food. No plan: "No current plan" / "Your plan starts from <date>" |

Extra rows when there is no plan: "No current plan" / "Your plan starts from <date>" (same words as Home, D-124).
All words come from the Home page, nothing new is invented. No "gym" word, no grey boxes (ui-wording rules).

## Look
- There is **no widget board** in `design/screens/` yet. Step 1 of the build is a new board
  `ClientWidgets.dc.html` (all 3 widgets, every size, light + dark, brand colour) for Probid's OK before the
  native code. Colours only from the theme tokens + the brand colour set in Settings → Branding (same as D-119).
- Light / dark follows the phone. Dark uses the white-letter TWV logo.

## Live data (how the widget stays fresh)
1. **Server:** one small new endpoint `GET /api/me/widget/` (client only) built from the same code as
   `me/home/` (`ClientHomeView`), so the widget never disagrees with Home. It returns today **and tomorrow**, so the
   widget can switch to the new day at midnight without the internet. Backend tests for it.
2. **App open:** every time Home loads or the client logs something (workout, meal, water, check-in) the app writes
   the new snapshot for the widget at once and tells the widget to redraw (Flutter package `home_widget`).
3. **App closed:** a background job (Android WorkManager, iPhone WidgetKit timeline) fetches `me/widget/` about
   every 30 min (the shortest the phones allow), plus at midnight.
4. **Coach changes the plan:** the server already sends a push; we add a silent "refresh widget" push so the widget
   updates within a minute even when the app is closed (Android; iPhone only after the APNs key).

## Offline
- The widget always shows the last snapshot, with a small "Updated 10:42" line when it is more than 1 hour old.
- **Log water popup** Save without internet: the number goes up on the widget at once and the log goes into the same offline
  outbox as the app (`Idempotency-Key`, D-07); it syncs when the phone is online. One tap = one log (UI rule).
- Log out clears the widget. "Keep me logged in" off: the widget shows "Sign in to see your day" after the app
  closes.

## How it is built (21 Dec)
- **Server:** `GET me/widget/` (activity/widget.py) from the same code as Home (`home_week`, `day_view`,
  `checkin_today`, `_package_starts`), today + tomorrow, brand colour, glass size. `POST me/widget/token/` gives the
  app a **widget key** for this login (WidgetToken, only the SHA-256 kept, one per login session, dies with Log out /
  Log out of all others / password reset; only an active client gets in). The key reaches only the widget views
  (`Authorization: Widget <key>`): `me/widget/` and `POST me/widget/water/ {total, date}` (same rules as the app's
  water sheet; `Idempotency-Key` works with the widget key too). Why a key and not the login tokens: the app refreshes
  and rotates its own tokens; a closed widget using them would log the app out. Tests `test_widget_d125.py`.
- **App (Flutter):** `lib/core/home_widgets/` with `home_widget` 0.11.0. After sign in (approved client, "Keep me
  logged in" on) it gets the key, saves the snapshot and redraws; again 2 s after any write / server change / app
  resume (`Fresh` pings). Sign out wipes it. Widget taps open `twvwidget://open?route=<page>`; Food's Mark as eaten
  opens `/food?meal=<id>&eat=1` (the meal's Mark as eaten choice opens by itself).
- **Android:** native RemoteViews widgets (Kotlin, `android/.../widgets/`): TodayWidget, WaterWidget, WorkoutWidget,
  FoodWidget, colours from the app theme (values / values-night), brand colour put on in code, rings and bars drawn
  as pictures. Not Jetpack Glance: plain RemoteViews works on every Android the app supports and needs no Compose.
  WidgetRefreshWorker (WorkManager, every 30 min, online) fetches with the key; a refused key → "Sign in to see your
  day". **Log water popup** = WaterPopupActivity (see-through, over the home screen, not in recent apps): the app's
  sheet words, Save updates the widgets at once and WaterSyncWorker sends it when online (retries, one per day).
  Font: the phone's own (widgets cannot use Plus Jakarta Sans).
- **iPhone (code written 21 Dec, not tested):** SwiftUI widgets in the existing WorkoutLive extension (D-123),
  file `ios/LiveActivity/TwvWidgets.swift`, listed in `WorkoutLiveBundle.swift`: TwvToday (medium + large),
  TwvWater (small), TwvWorkout (small), TwvFood (small + medium). They read the same JSON (`twv_json`, `twv_key`,
  `twv_api`) from the App Group `group.com.trainwithvimal.app` and refresh themselves every 30 min + at midnight
  with the widget key. Log water opens the app's Log water sheet (`/food?water=1`; iPhone widgets cannot show a
  popup). Taps use `twvwidget://` (added to Runner Info.plist). Entitlements: `Runner/Runner.entitlements` and
  `LiveActivity/WorkoutLive.entitlements` carry the App Group.
  **Mac steps (Probid, Xcode):** 1) open `ios/Runner.xcworkspace`; 2) WorkoutLive target > Build Phases > Compile
  Sources: add `TwvWidgets.swift` (if the target was not made yet, follow D-123 first); 3) Runner and WorkoutLive >
  Signing & Capabilities > + App Groups > tick `group.com.trainwithvimal.app`; 4) run on the iPhone, long-press the
  home screen > + > Train With Vimal. **Blocker:** a free Apple ID (personal team) most likely cannot use App
  Groups, so the widgets will show "Sign in" until the paid Apple Developer account is in.

## Order
1. Board `ClientWidgets.dc.html` → Probid OK.
2. Backend `me/widget/` + tests.
3. Android widgets + background refresh + water button → APK test on the phone.
4. iPhone widgets (code done 21 Dec) → Mac test with Probid (needs the paid Apple account for App Groups).
Docs (tracker AJ 2–3, status.md, CURRENT.md, changes.md, memory) updated with each step.

## 25 Dec changes (Probid, board OK)
- Workout widget with more detail (row 3 above): Android picks the big or small layout by the widget's width
  (twv_widget_workout_big.xml / twv_widget_workout.xml, redrawn on resize); iPhone systemMedium shows the list.
  `me/widget/` workout adds `ex_list` [{name, line, sets, sets_done}], `sets`, `sets_done`, `last` {date, minutes}.
- Dark phone: widget ground #2C2E35 (was #17181B), lines / sub rows / icon grounds lifted to match (Android
  values-night/widget_colors.xml, iPhone `twvBg`).

- 26 Dec: on a rest day the big Workout widget shows "Next: <name> · <day>" and that workout's exercises
  (`next` in `me/widget/`), so the space is not empty.

- 26 Dec (phone test, Tara): a tall narrow Workout widget got the wide layout and every line was cut. Android 12+ now
  gets one layout per size (RemoteViews size map): 2×2 small, 2×3 / 2×4 tall (details, list below, 4 or 6 rows),
  4×2+ wide (list beside). Older Android picks from the widget size.

## Open questions for Probid
1. ~~Which widgets?~~ Probid 21 Dec: add Food too → 4 widgets.
2. ~~Water button~~ Probid 21 Dec: Log water popup instead of +250 ml. Board OK 21 Dec.
3. Trainer / admin widget (e.g. "3 check-ins to review"): later, OK?
4. Food: Mark as eaten opens the app (so the photo option stays). Logging straight from the widget: later?
