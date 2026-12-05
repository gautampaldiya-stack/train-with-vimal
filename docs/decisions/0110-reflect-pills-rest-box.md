# D-110 · Changes reach the client live, choice pills, rest time box everywhere

**Date:** 2026-12-05 · **Asked by:** Probid (answers to the "baki kaam" list: 6 first, then 7, 4, 80).

## Choice questions (6)
Every single / multiple choice question whose options have no subtitle, icon or hint shows its options as a grid
of equal pills, like sleep hours (`CkChoiceGrid`), never a long list: short labels 4 a row on the phone (7 on the
web), up to 10 letters 3 a row, up to 32 letters 2 a row (text on two lines), longer ones one a row. "Other" is one
more pill and opens its text box under the grid. Options with a subtitle / icon / hint keep the option cards.

## Rest time box (7)
The web logger and the Edit / Log workout page use the same idea as the phone logger: the rest line turns into a
blue-edged time box (`RestTimeBox`, logger_menus.dart), the time selected, digits from the right ("130" = 1:30),
Enter / Tab / tap elsewhere saves, Esc cancels. The panel with the stepper is only for a running rest now.

## Onboarding photos (tracker K67)
"You're all set" shows the three start photos under the Measurements row, not only "3 photos".

## Live changes (tracker 80)
`apps/common/reflect.py`: saves / deletes of ProgramAssignment, DaySwap, Program / Week / Day / Exercise,
MealPlanAssignment, MealPlan / Meal / Option / Item, Habit(Assignment), SupplementPlan / Item / Assignment, Form,
Question, FormSchedule, ClientPackage and ClientProfile mark the clients they touch (shared plans and forms are
turned into clients once, at the end). At commit (or at the end of the request) each client gets one realtime
`plan_updated` {kinds} and their trainer + the admins get `client_changed` {client, kinds}. The person who made the
change gets nothing; the client's own profile saves are not sent. App: Train, Home, Food, Habits, Check-ins and More
reload on `plan_updated`; the staff client profile reloads (0.6 s debounce) on `client_changed` for that client.

## Dropped from the list (Probid)
Home progress card comparison (tracker 71), exercise GIF import (59d). Train strip keeps the day name like Food.
