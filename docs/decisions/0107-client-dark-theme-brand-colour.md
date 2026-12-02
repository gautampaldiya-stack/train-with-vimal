# D-107 · Dark theme (client, coach, admin) and the gym's brand colour

**Date:** 2026-12-02 · **Asked by:** Probid (theme + brand colour out of park: "ha dono me ek hi color", "phone ki
setting but ache se dikhe, kahi faltu ka na ho", "dono part ek ke baad ek ... ache se karna"; "ok start kro").
Part 2 (coach / admin dark mode) done the same day.

## What the person sees
- **Client app:** More → Units & preferences → **Appearance**: Light / Dark / Like my phone (`auth/me` `theme`
  light / dark / system). Save switches the whole app at once; toast "Preferences saved · … · dark" with Undo.
  The My account row shows it: "lb · in · fl oz · dark". A new client starts with the gym's default
  (Settings → Branding → Default theme for clients, unchanged since D-53).
- **Log in, join, forgot / reset password, intro** (nobody signed in): follow the phone's light / dark setting.
  Board pictures there turn their white and pale grey shapes (walls, plants, vase) dark grey on the dark theme so
  nothing glares; people, skin and the brand blue keep their colours (`core/widgets/ill.dart`). The logo is the
  white-letter one on dark (`assets/logo_dark.svg`).
- **Coach and admin (part 2, same day):** My profile → Account → **Appearance** (Light / Dark / Like my phone),
  saved at once, only on their own screens. Every coach / admin screen has the dark look (week pills, filter chips,
  calendar off-hours and weekend, switches, QR code stays black on white).
- **Brand colour:** one colour for everyone. Admin Settings → Branding → Apply (or Reset) changes it at once in the
  admin's own app; other people get it from `GET gym/` (public) the next time the app opens. Buttons, links,
  selected tabs, progress bars, the Home hero and the picked chips use it, on client and staff screens alike. The
  default `#2563EB` keeps the board's exact colours. A very light brand colour is darkened for buttons so white text
  still reads.

## How it works (app)
- `AppColors` (`core/theme/colors.dart`) holds two palettes: `_L` (the board values, unchanged) and `_D` (dark).
  Its fields are swappable statics; `AppColors.load(dark:, brand:)` copies one palette in and `Brand.put` derives
  the accent family (accent, hover, soft, ring, text, pick, hero) from the brand colour.
- `AppTheme` (`app/app_theme.dart`) decides dark or light (`wantDark`: signed out → phone; staff → light; client →
  `me.theme`, `system` → phone), listens to the session and the phone's setting, caches the brand colour on the
  device (opens in it straight away), and on a change reloads the colours, rebuilds ThemeData and every widget.
- New tokens: `onAccent` (always white: text on the brand colour), `onInk` (text on the black "picked" fill, which
  turns light on dark: white on light, near black on dark), `segOn` (the picked part of a segmented control),
  `shade` (dark shade over a photo / video, both themes). `black` stays true black (video player).
- Because colours change at run time, widgets no longer use `const` with `AppColors` and `AppText` styles are
  getters.

## Server
- Nothing new: `User.theme`, `GymSettings.accent_color` / `theme` and `gym/` were there (D-53). Tests
  (`tests/test_theme_d107.py`): client saves dark / system / light, a wrong value is refused in the error shape, the
  brand colour is public and only changes on Apply / Reset, only the admin can change it.

## Checked
- Browser 390 and 1280 (plus 600–1024 on the main pages): log in, forgot, intro, Today, Training, logger, Nutrition,
  Log food, Habits, Progress, Check-ins + form, Library, My account, Privacy, Units sheet, in dark and light; brand
  colour #E11D48 on client, trainer and admin. Flutter web debug: dark → light switch live, no assertion.
