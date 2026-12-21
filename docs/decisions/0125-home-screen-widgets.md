# D-125 · Phone home-screen widgets (tracker AJ 2 + 3) — PLAN, waiting for Probid's OK

**Date:** 2026-12-20 · **Asked by:** Probid ("Hame widgets banane hai phones ke liye") · **Status:** plan only, no code yet

## Who gets widgets
- **Clients only** (Android + iPhone). Trainer / admin: no widget for now (they work on the full app or web).
- Web has no home-screen widgets.
- Not signed in, or signed in as staff: the widget shows the TWV logo + "Sign in to see your day" (tap = app).

## The 4 widgets (Food added by Probid 21 Dec)

| # | Widget | Size (Android cells / iPhone) | Shows | Tap |
|---|---|---|---|---|
| 1 | **Today** | 4×2, can grow to 4×3 / iPhone medium + large | Day + date ("Sun 20 Dec"), today's workout (name, "6 exercises", or Done ✓ / Rest day / Missed), next meal not logged yet (name, time, kcal), water (1.5 of 3 L + bar), check-in if due ("Daily check-in · due today") | Each row opens its page: Train on that day, Food, Water sheet, Check-in |
| 2 | **Water** | 2×2 / iPhone small | Ring with litres of target, **Log water** button (Probid 21 Dec: not +250 ml) | Opens the **Log water popup**, same as the app's sheet: Water · today, Target 3 L · set by your coach, ml / L, − / total / +, "1 L to go · 4 glasses more", Cancel / Save. Android: a small popup over the home screen, the full app does not open. iPhone: widgets cannot show a popup, so it opens the app on that sheet |
| 3 | **Workout** | 2×2 / iPhone small | Today's workout name + exercises count, or "Rest day" / "Done ✓" / "Your plan starts <date>"; **Start** button | Start opens the logger on today's workout |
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

## How it is built
- **Flutter:** `home_widget` (pub.dev 0.11.0) to share the snapshot + redraw; `workmanager` for the Android
  background fetch; water + button handled in Flutter's background callback (same outbox code).
- **Android:** native widget code in Kotlin (Jetpack Glance), 3 widget providers in `android/app`.
  Testable here: build the APK pointing at LIVE and try on Probid's moto g54.
- **iPhone:** a WidgetKit (SwiftUI) extension `TwvWidgets` sharing data through an App Group, same JSON.
  Log water opens the app's sheet on iPhone. **The cloud has no Mac**, so the iPhone code is
  written here but the target is added and tested on Probid's Mac in Xcode (same as D-123), with a step list.
  Lock-screen widgets: later.

## Order
1. Board `ClientWidgets.dc.html` → Probid OK.
2. Backend `me/widget/` + tests.
3. Android widgets + background refresh + water button → APK test on the phone.
4. iPhone widgets → Mac test with Probid.
Docs (tracker AJ 2–3, status.md, CURRENT.md, changes.md, memory) updated with each step.

## Open questions for Probid
1. ~~Which widgets?~~ Probid 21 Dec: add Food too → 4 widgets.
2. ~~Water button~~ Probid 21 Dec: Log water popup instead of +250 ml. Board OK 21 Dec.
3. Trainer / admin widget (e.g. "3 check-ins to review"): later, OK?
4. Food: Mark as eaten opens the app (so the photo option stays). Logging straight from the widget: later?
