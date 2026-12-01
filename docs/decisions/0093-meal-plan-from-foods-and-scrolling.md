# D-93 · Meal plan numbers come from the foods; mouse wheel and scrollbar rules

**Date:** 2026-12-01 · **Asked by:** Probid (tracker 79 and the 1 Dec screenshots)

## Meal plan numbers (tracker 79)
- A meal plan's `kcal_target`, `protein_g`, `carbs_g`, `fat_g` and each `Meal.kcal_target` are what the foods add
  up to: the default option of each meal (the every-day meals; a client copy with only weekday meals uses all).
  `nutrition.services.sync_targets` runs on every structure save (library builder, client "Edit for X") and in
  `seed_demo`; migration `nutrition 0012` fills old plans. The four fields are read-only in the API (a typed value
  is ignored, old app builds still send it). `fibre_g` and `water_ml` stay the coach's own.
- New plans start empty at 0 kcal. New meal plan modal: name + diet. Add / Edit meal: name + time. Probid 1 Dec:
  no Edit targets and no fibre in the builder; the Water cell shows the plan's default ("Set per client on their
  profile"). Water is set per client on the client profile.
- "Clients on this plan" (`GET meal-plans/<id>/clients/`) gives each client's `day` {kcal, protein, carbs, fat}:
  their own copy's numbers when they have one, else the master's.
- Water target per client: `PATCH clients/<id>/ {"water_ml": 500..8000, steps of 250}` sets the client's own target
  on their water habit (ml, or glasses of 250 ml) and turns water on. `overview.toggles.water_ml` = what the water
  card shows (`water_goal`).

## Scrolling (`core/widgets/app_scroll_behavior.dart`, set on MaterialApp)
- Mouse wheel over a sideways scroller no taller than 140 px (chips, tabs, week strip) scrolls it sideways; at its
  end the page takes the wheel. Taller sideways areas (tables) are left alone. Trackpad sideways swipes unchanged.
- Computer (Windows / macOS / Linux, web too): a vertical list that has more to scroll gets a 10 px right gutter,
  so the 4 px thumb runs beside the rows, never over them. Phones: no scrollbar, no gutter.

## Onboarding option names
- A profile question's option values never change (they fill the profile); the admin's new words go in
  `settings.opts[i].label` (max 80) and are shown in the setup step and every form.
