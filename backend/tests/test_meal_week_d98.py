"""D-98 (Probid 1 Dec): a meal plan is one week that repeats. The builder sends every day's meals plus the days
that have their own; the client sees that weekday's meals; the plan's numbers are the week's average; a logged meal
today follows its name when the day gets its own meals."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.nutrition.models import Food, MealDayState, MealPlan, MealPlanAssignment

M = "/api/v1/meal-plans/"


def _meal(name, time, food, qty=1):
    return {"name": name, "time": time, "kcal_target": 0, "options": [{"name": "A", "is_default": True, "items": [
        {"food": str(food.id), "quantity": qty, "unit": None, "order": 0}]}]}


def test_week_with_own_days_and_average(admin):
    food = Food.objects.filter(owner_client__isnull=True, kcal__gt=50).first()
    new = admin.post(M, {"name": "Week plan", "diet": "veg"}, format="json").json()
    every = [_meal("Breakfast", "08:00", food, 100)]
    r = admin.put(f"{M}{new['id']}/structure/", {"meals": every, "days": {"6": [_meal("Brunch", "11:00", food, 300)]}},
                  format="json")
    assert r.status_code == 200, r.content
    p = MealPlan.objects.get(id=new["id"])
    assert p.meals.filter(weekday__isnull=True).count() == 1 and p.meals.get(weekday=6).name == "Brunch"
    one = food.per_grams(100)["kcal"]
    # 6 days of 100 g + Sunday 300 g → average 900 / 7 × (kcal per 100 g)
    assert abs(p.kcal_target - round(float(one) * 900 / 700)) <= 1
    body = admin.get(f"{M}{new['id']}/").json()
    assert {m["weekday"] for m in body["meals"]} == {None, 6}
    # dropping Sunday from `days` makes it the every-day meals again
    meals = [{**every[0], "id": next(m["id"] for m in body["meals"] if m["weekday"] is None)}]
    assert admin.put(f"{M}{new['id']}/structure/", {"meals": meals}, format="json").status_code == 200
    assert not p.meals.filter(weekday=6).exists() and p.meals.count() == 1
    bad = admin.put(f"{M}{new['id']}/structure/", {"meals": every, "days": {"9": every}}, format="json")
    assert bad.status_code == 400


def test_client_sees_the_days_meals_and_log_follows(admin, client_user):
    riya = User.objects.get(email="riya@example.com")
    a = MealPlanAssignment.objects.filter(client=riya, status="active").first()
    a.custom_plan = None
    a.save(update_fields=["custom_plan"])
    plan = a.plan
    today = timezone.localdate()
    body = admin.get(f"{M}{plan.id}/").json()
    every = [m for m in body["meals"] if m["weekday"] is None]
    breakfast = next(m for m in every if m["name"] == "Breakfast")
    MealDayState.objects.filter(client=riya, date=today).delete()
    st = MealDayState.objects.create(client=riya, date=today, meal_id=breakfast["id"], status="logged",
                                     logged_at=timezone.now())

    def clean(m):
        return {"name": m["name"], "time": m["time"], "kcal_target": 0, "options": [
            {"name": o["name"], "is_default": o["is_default"], "items": [
                {"food": i["food"], "quantity": i["quantity"], "unit": i["unit"]} for i in o["items"]]}
            for o in m["options"]]}

    own = [clean(m) for m in every] + [{**clean(every[0]), "name": "Extra snack", "time": "22:00"}]
    r = admin.put(f"{M}{plan.id}/structure/", {"meals": every, "days": {str(today.weekday()): own}}, format="json")
    assert r.status_code == 200, r.content
    st.refresh_from_db()
    assert st.meal.weekday == today.weekday() and st.meal.name == "Breakfast" and st.status == "logged"
    names = [m["name"] for m in client_user.get(f"/api/v1/me/food/?date={today}").json()["meals"]]
    assert "Extra snack" in names
    other = today + timedelta(days=1)
    names = [m["name"] for m in client_user.get(f"/api/v1/me/food/?date={other}").json()["meals"]]
    assert "Extra snack" not in names


def test_duplicate_keeps_the_days(admin):
    food = Food.objects.filter(owner_client__isnull=True, kcal__gt=50).first()
    new = admin.post(M, {"name": "Dup week", "diet": "veg"}, format="json").json()
    admin.put(f"{M}{new['id']}/structure/", {"meals": [_meal("Breakfast", "08:00", food)],
                                             "days": {"2": [_meal("Wed lunch", "13:00", food)]}}, format="json")
    d = admin.post(f"{M}{new['id']}/duplicate/").json()
    assert MealPlan.objects.get(id=d["id"]).meals.get(weekday=2).name == "Wed lunch"
