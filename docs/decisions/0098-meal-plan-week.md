# D-98 · A meal plan is one week (Mon–Sun) that repeats

**Date:** 2026-12-01 · **Asked by:** Probid ("weeks and days se meal plan likhna padega …? ek week ka plan rahe …
usme days hai, unme each day ka meals copy and add edit kar sakte hai"). Plan agreed: no weeks, one week that repeats.

## Decision
- A meal plan has no weeks. It is one week, Monday to Sunday, that repeats for the whole package.
  - Workouts have weeks because the load goes up week by week.
  - Food stays the same week to week.
- **Storage** stays as it was. A meal with no weekday is an every-day meal. A meal with a weekday (0 = Monday) is that
  day's own meal. A day with own meals shows only those (`meals_on`). Master plans can now have own days too, not
  only client copies.
- **Library builder** (`/nutrition/<id>`): a day strip (Mon … Sun with each day's kcal, a dot on a day that differs).
  - **Apply to every day** is on when all days are the same. On, an edit goes to all 7 days. Off, only the picked day
    changes. Turning it on when days differ asks first.
  - **Copy <day> to…**: tick days or "All other days".
  - Meal ⋯ → **Copy meal to…**: replaces the meal of the same name on that day, else adds it by its time.
  - The calories card shows the picked day. The strip line shows that day and the week's average.
  - Publish sends `{meals, days}`. The meals most days share become the every-day meals; the other days become days
    of their own.
- **Client profile → Meal plan → Edit for X**: it already had the day strip and Apply to every day. It now also has:
  - the builder's meal head (clock tile, "8:00 am · 536 kcal");
  - **Copy <day> to…** and meal ⋯ → **Copy meal to…**. These save the current day first, then each picked day,
    for this client only.
  - On each picked day, a meal of the same name keeps its id, so what the client already logged stays logged.
- **Numbers**: the plan's kcal / protein / carbs / fat (and `planned`) = the week's average a day. A plan with the
  same meals every day is unchanged.
- **Logs follow**:
  - The trigger is a week edit where a meal goes away, or where a day gets its own meals.
  - What moves: a client's today-and-later logged / skipped day state, and its plan food logs.
  - Where to: the meal of the same name that shows that day (`_carry_week`).
- Duplicate plan keeps the days.
- **Client app**: shows that weekday's meals (unchanged code path, `meals_on`).

## API
`PUT meal-plans/<id>/structure/` takes `{meals: [...], days: {"0".."6": [...]}}`. A weekday left out of `days` uses
the every-day meals.
