# D-135 · Food page has no "This week" card

**Date:** 2026-12-31 · **Asked by:** Probid ("food me se this weeks wala card hatao")

## What
- The client Food page (phone and web) no longer shows the "This week" card (seven calorie bars, dashed target
  line, week average, the picked bar's numbers). Order now: day strip → Today's calories → Water → My plan / Food log.
- A past day's numbers: tap the day in the strip (Today's calories shows that day), or History.
- Boards `ClientMealNutrition` / `ClientMealNutritionWeb` still draw the card; the app leaves it out on purpose.

## Code
- `app/lib/features/client/food/food_screen.dart`: `_weekCard`, `_DashLine`, `_DashPainter` removed.
- `food_model.dart`: `weekSel`, `pickWeek` removed.
- Backend unchanged: `me/food/` still sends `week`, the strip reads it for its ticks.
