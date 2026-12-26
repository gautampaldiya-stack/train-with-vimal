"""My package pages (Probid 19 Dec 2026): current / upcoming / past packages, a package's detail, its workout plan
week by week (what changed, Done / Missed) and its meal plan (what the coach changed that week). The client sees
a scheduled package's plans before it starts too (always, no switch); staff see the same pages."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.nutrition.models import MealItem, MealPlan, MealPlanWeek
from apps.packages import detail, services
from apps.packages.models import ClientPackage
from apps.training.models import Program, ProgramAssignment, ProgramExercise

from .conftest import login


@pytest.fixture(autouse=True)
def on_a_monday(monkeypatch):
    real = timezone.localdate
    day = services.next_monday(real())
    monkeypatch.setattr(timezone, "localdate", lambda *a, **k: real(*a, **k) if a or k else day)
    return day


@pytest.fixture
def isha(db):
    u = User.objects.get(email="isha@example.com")
    ClientPackage.objects.filter(client=u).delete()
    return u


@pytest.fixture
def isha_app(isha):
    return login("isha@example.com")


def _body(**kw):
    prog = Program.objects.filter(is_master=True, archived_at__isnull=True).first()
    mp = MealPlan.objects.filter(is_master=True, deleted_at__isnull=True).first()
    return {"name": "12 weeks", "weeks": 4, "program": str(prog.id), "meal_plan": str(mp.id), **kw}


def _url(c, *rest):
    return "/".join([f"/api/v1/clients/{c.id}/packages", *rest, ""])


def test_running_package_pages(admin, isha, isha_app):
    r = admin.post(_url(isha), _body(), format="json")
    assert r.status_code == 201, r.content
    pid = r.json()["current"][0]["id"]
    page = isha_app.get("/api/v1/me/package/").json()
    assert page["current"]["id"] == pid and page["upcoming"] == [] and page["history_count"] == 0
    d = isha_app.get(f"/api/v1/me/package/{pid}/").json()
    assert d["can_open_plans"] and "price" not in d and d["plans"]["workout"]
    w = isha_app.get(f"/api/v1/me/package/{pid}/workout/").json()
    assert len(w["weeks"]) == 4 and w["weeks"][0]["state"] == "this" and w["weeks"][0]["same"] is None
    assert len(w["weeks"][0]["days"]) == 7 and w["weeks"][1]["same"] in (True, False)
    m = isha_app.get(f"/api/v1/me/package/{pid}/meals/").json()
    assert m["plan"]["meals"] and len(m["weeks"]) == 4
    # a done workout lists what was done, per exercise, with its sets
    from apps.training.models import SetLog, WorkoutLog
    pe = ProgramExercise.objects.filter(day__week__program__name=w["plan"]).select_related("exercise").first() \
        or ProgramExercise.objects.select_related("exercise").first()
    log = WorkoutLog.objects.create(client=isha, date=timezone.localdate(), status="completed", name="Upper")
    SetLog.objects.create(workout=log, exercise=pe.exercise, set_number=1, weight_kg=60, reps=8, done=True)
    w = isha_app.get(f"/api/v1/me/package/{pid}/workout/").json()
    today = [d for d in w["weeks"][0]["days"] if d["date"] == timezone.localdate().isoformat()][0]
    did = today["done"][0]["exercises"]
    assert today["status"] == "done" and did[0]["name"] == pe.exercise.name and "× 8" in did[0]["sets"][0]
    # staff get the same, with the money
    s = admin.get(_url(isha, pid, "detail")).json()
    assert "price" in s and admin.get(_url(isha, pid, "workout")).status_code == 200


def test_workout_week_changes_are_listed(admin, isha, isha_app):
    pid = admin.post(_url(isha), _body(), format="json").json()["current"][0]["id"]
    cpk = ClientPackage.objects.get(id=pid)
    prog = cpk.program_assignment.effective_program
    pe = ProgramExercise.objects.filter(day__week__program=prog, day__week__number=2).first()
    if pe is None:
        pytest.skip("plan has no week 2 exercises")
    # a client copy so the master stays as it is
    if prog.is_master:
        from apps.training.services import customise_for_client

        prog = customise_for_client(cpk.program_assignment, actor=None)
        pe = ProgramExercise.objects.filter(day__week__program=prog, day__week__number=2).first()
    pe.sets = pe.sets + 1
    pe.save()
    w = isha_app.get(f"/api/v1/me/package/{pid}/workout/").json()
    week2 = w["weeks"][1]
    assert week2["same"] is False and any(pe.exercise.name in c for c in week2["changes"])


def test_meal_changes_recorded_for_the_week(admin, isha, isha_app):
    pid = admin.post(_url(isha), _body(), format="json").json()["current"][0]["id"]
    cpk = ClientPackage.objects.get(id=pid)
    ma = cpk.meal_assignment
    isha_app.get(f"/api/v1/me/package/{pid}/meals/")  # the week's start is kept
    assert MealPlanWeek.objects.filter(assignment=ma, week=1).exists()
    from apps.nutrition.services import client_copy

    copy, _ = client_copy(ma, actor=None)
    ma.refresh_from_db()
    item = MealItem.objects.filter(option__meal__plan=copy).first()
    item.quantity = item.quantity + 50
    item.save()
    detail.record_meal_weeks({copy.id})
    m = isha_app.get(f"/api/v1/me/package/{pid}/meals/").json()
    assert any(item.food.name in c for c in m["weeks"][0]["changes"])


def test_scheduled_package_plans_always_shown(admin, isha, isha_app, on_a_monday):
    start = on_a_monday + timedelta(days=7)
    # an older plan with no end date must not show up as the new package's plan
    older = Program.objects.filter(is_master=True, archived_at__isnull=True).exclude(id=_body()["program"]).first()
    ProgramAssignment.objects.create(client=isha, program=older, start_date=on_a_monday - timedelta(days=70),
                                     status="active")
    r = admin.post(_url(isha), _body(start_date=str(start)), format="json")
    pid = r.json()["up_next"][0]["id"]
    page = isha_app.get("/api/v1/me/package/").json()
    assert page["upcoming"][0]["id"] == pid
    assert isha_app.get(f"/api/v1/me/package/{pid}/").json()["can_open_plans"] is True
    w = isha_app.get(f"/api/v1/me/package/{pid}/workout/").json()
    assert w["weeks"][0]["state"] == "later" and all(d["status"] in ("planned", "rest") for d in w["weeks"][0]["days"])
    own = Program.objects.get(id=_body()["program"])
    assert w["plan"] == own.name and w["weeks"][0]["plan"] == own.name
    assert isha_app.get(f"/api/v1/me/package/{pid}/meals/").status_code == 200


def test_drafts_and_other_clients_are_hidden(admin, isha, isha_app, client_user):
    r = admin.post(_url(isha), _body(draft=True), format="json")
    pid = r.json()["drafts"][0]["id"]
    assert isha_app.get(f"/api/v1/me/package/{pid}/").status_code == 404
    assert client_user.get(f"/api/v1/me/package/{pid}/").status_code == 404
    assert admin.get(_url(isha, pid, "detail")).status_code == 200
    assert isha_app.get("/api/v1/me/package/past/").json() == {"count": 0, "offset": 0, "results": []}
