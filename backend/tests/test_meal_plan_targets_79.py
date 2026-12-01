"""Tracker 79 (Probid 1 Dec): a meal plan's calories, protein, carbs and fat are what its foods add up to. The
New plan modal asks no target, a typed target is ignored, and saving the meals (library builder or a client's
own copy) brings the plan's and each meal's numbers up to date. Fibre and water stay the coach's own."""
from apps.accounts.models import User
from apps.nutrition.models import Food, MealPlan, MealPlanAssignment

M = "/api/v1/meal-plans/"


def _meals(plan_json, foods):
    out = []
    for i, m in enumerate(plan_json["meals"]):
        items = [{"food": str(f.id), "quantity": 1, "unit": str(f.default_unit_id) if f.default_unit_id else None,
                  "order": 0} for f in foods[i:i + 1]]
        out.append({"id": m["id"], "name": m["name"], "time": m["time"], "kcal_target": 999,
                    "options": [{"name": "A", "is_default": True, "items": items}]})
    return out


def test_new_plan_starts_at_zero_and_adds_up_from_foods(admin):
    new = admin.post(M, {"name": "From foods", "diet": "veg", "kcal_target": 3000}, format="json").json()
    assert new["kcal_target"] == 0 and new["protein_g"] == 0 and len(new["meals"]) == 4
    foods = list(Food.objects.filter(owner_client__isnull=True, kcal__gt=50).order_by("name")[:4])
    r = admin.put(f"{M}{new['id']}/structure/", {"meals": _meals(new, foods)}, format="json")
    assert r.status_code == 200, r.content
    p = admin.get(f"{M}{new['id']}/").json()
    assert p["kcal_target"] == p["planned"]["kcal"] > 0
    assert p["protein_g"] == round(p["planned"]["protein"])
    assert all(m["kcal_target"] != 999 for m in p["meals"])  # a meal's number is its foods too
    # typed calories are ignored; fibre and water are the coach's
    r = admin.patch(f"{M}{new['id']}/", {"kcal_target": 1234, "protein_g": 1, "fibre_g": 35, "water_ml": 3500},
                    format="json")
    assert r.status_code == 200
    p2 = MealPlan.objects.get(id=new["id"])
    assert (p2.kcal_target, p2.fibre_g, p2.water_ml) == (p["kcal_target"], 35, 3500)


def test_client_copy_adds_up_from_its_own_foods(trainer):
    riya = User.objects.get(email="riya@example.com")
    a = MealPlanAssignment.objects.filter(client=riya, status="active").first()
    url = f"/api/v1/clients/{riya.id}/meal-plans/{a.id}/meals/"
    food = Food.objects.filter(owner_client__isnull=True, kcal__gt=100).first()
    r = trainer.put(url, {"weekday": 0, "every_day": True, "meals": [
        {"name": "Only meal", "time": "09:00", "kcal_target": 50,
         "options": [{"name": "A", "is_default": True, "items": [
             {"food": str(food.id), "quantity": 2, "unit": str(food.default_unit_id) if food.default_unit_id else None}]}]}]},
        format="json")
    assert r.status_code == 200, r.content
    a.refresh_from_db()
    copy = a.custom_plan
    meal = copy.meals.get()
    assert meal.kcal_target == copy.kcal_target > 50


def test_coach_sets_the_clients_water_target(trainer, client_user):
    from django.utils import timezone

    from apps.nutrition.services import water_goal, water_habit

    riya = User.objects.get(email="riya@example.com")
    url = f"/api/v1/clients/{riya.id}/"
    assert trainer.patch(url, {"water_ml": 3100}, format="json").status_code == 400  # steps of 250
    assert trainer.patch(url, {"water_ml": 100}, format="json").status_code == 400
    r = trainer.patch(url, {"water_ml": 3500}, format="json")
    assert r.status_code == 200, r.content
    assert water_goal(water_habit(riya, timezone.localdate())) == 3500
    assert trainer.get(f"/api/v1/clients/{riya.id}/overview/").json()["toggles"]["water_ml"] == 3500
    # the client's water card shows it
    day = client_user.get("/api/v1/me/food/").json()
    assert day["water"]["goal_ml"] == 3500
