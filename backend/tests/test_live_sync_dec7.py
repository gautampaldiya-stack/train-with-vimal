"""Probid 7 Dec 2026: what a client logs reaches their other devices and their coach at once; a planned food can be
replaced (skipped + the picked food logged in one save)."""
import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.nutrition.models import FoodLogEntry, MealDayState
from apps.notifications import realtime


@pytest.fixture
def sent(monkeypatch):
    out = []
    monkeypatch.setattr(realtime, "send_to_user", lambda uid, ev, payload: out.append((uid, ev, payload)))
    return out


def _today():
    return timezone.localdate().isoformat()


def _riya():
    return User.objects.get(email="riya@example.com")


def _meal(c):
    day = c.get("/api/v1/me/food/", {"date": _today()}).json()
    return next(m for m in day["meals"] if len(m["items"]) >= 2 and m["pill"] not in ("logged", "skipped"))


def test_client_food_log_tells_her_devices_and_her_coach(client_user, sent):
    riya = _riya()
    r = client_user.post("/api/v1/me/food-log/", {"meal_name": "Snack", "name": "Banana", "kcal": 90,
                                                   "date": _today()}, format="json")
    assert r.status_code == 201, r.content
    assert (riya.id, "data_changed", {"kinds": ["food"]}) in sent
    trainer_id = riya.client_profile.trainer_id
    to_coach = [p for uid, ev, p in sent if uid == trainer_id and ev == "client_changed"]
    assert to_coach and to_coach[0] == {"client": str(riya.id), "kinds": ["food"]}
    admin = User.objects.get(email="vimal@trainwithvimal.com")
    assert admin.id in [uid for uid, ev, _ in sent if ev == "client_changed"]


def test_refused_write_and_reads_send_nothing(client_user, sent):
    client_user.get("/api/v1/me/home/")
    r = client_user.post("/api/v1/me/food-log/", {"meal_name": "Snack", "date": _today()}, format="json")
    assert r.status_code == 400
    assert not sent


def test_staff_writes_are_not_client_logs(trainer, sent):
    trainer.get("/api/v1/me/")
    assert not [1 for _, ev, _ in sent if ev == "data_changed"]


def test_replace_skips_the_planned_food_and_logs_the_new_one(client_user):
    from apps.nutrition.models import Food, MealPlan

    MealPlan.all_objects.update(allow_off_plan=True)
    meal = _meal(client_user)
    it = meal["items"][0]
    alt = Food.objects.exclude(id=it["food"]).filter(kcal__gt=0, owner_client__isnull=True).first()
    r = client_user.post("/api/v1/me/food-log/", {"meal_name": "anything", "food": str(alt.id), "quantity": 100,
                                                   "replaces": it["item"], "date": _today()}, format="json")
    assert r.status_code == 201, r.content
    e = FoodLogEntry.objects.get(id=r.json()["id"])
    assert e.meal_name == meal["name"] and e.swapped_from and e.food_id == alt.id
    st = MealDayState.objects.get(client__email="riya@example.com", date=_today(), meal_id=meal["id"])
    assert st.items[str(it["item"])] == "skipped"
    day = client_user.get("/api/v1/me/food/", {"date": _today()}).json()
    m = next(x for x in day["meals"] if x["id"] == meal["id"])
    assert next(x for x in m["items"] if x["item"] == it["item"])["state"] == "skipped"
    assert any(x["id"] == str(e.id) and x["swapped_from"] for x in day["log"])


def test_replace_refuses_a_food_not_in_her_plan(client_user):
    from apps.nutrition import services
    from apps.nutrition.models import MealItem

    mp = services._active_plan(_riya(), timezone.localdate())
    other = MealItem.objects.exclude(option__meal__plan=mp.followed).first()
    if other is None:
        pytest.skip("no other plan in the demo data")
    r = client_user.post("/api/v1/me/food-log/", {"meal_name": "Lunch", "name": "Dal", "kcal": 200,
                                                   "replaces": other.id, "date": _today()}, format="json")
    assert r.status_code == 400
    assert "replaces" in r.json()["error"]["fields"]
    assert not FoodLogEntry.objects.filter(client__email="riya@example.com", name="Dal", date=_today()).exists()
