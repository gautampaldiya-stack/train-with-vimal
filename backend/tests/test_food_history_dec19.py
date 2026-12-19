"""Food history (Probid 19 Dec 2026): a past day shows the meals of the plan the client had THAT day, also when the
plan has ended since; a day with nothing logged still shows, without any counts or calories; days after the plan
ended with nothing logged do not show."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.nutrition.models import FoodLogEntry, MealDayState, MealPlanAssignment


def _riya():
    return User.objects.get(email="riya@example.com")


def _meal_entries(client_user):
    d = client_user.get("/api/v1/me/history/", {"range": "month", "type": "meal", "limit": 40}).json()
    return {x["date"]: x["entries"][0] for x in d["days"]}, d


def test_ended_plan_days_still_show_and_unlogged_day_has_no_numbers(client_user):
    riya, today = _riya(), timezone.localdate()
    mp = MealPlanAssignment.objects.filter(client=riya, status="active").order_by("-start_date").first()
    assert mp is not None
    mp.start_date = min(mp.start_date, today - timedelta(days=20))
    mp.status, mp.end_date, mp.end_reason = "ended", today - timedelta(days=5), "ended"
    mp.save()
    gap = today - timedelta(days=8)  # inside the ended plan, nothing logged
    after = today - timedelta(days=2)  # after the plan ended, nothing logged
    for d in (gap, after):
        FoodLogEntry.objects.filter(client=riya, date=d).delete()
        MealDayState.objects.filter(client=riya, date=d).delete()

    days, page = _meal_entries(client_user)
    e = days[gap.isoformat()]
    assert e["not_logged"] is True and e["kcal"] == 0 and e["foods"] == 0 and e["logged"] == 0
    assert e["title"] == "Meals · not logged" and e["sub"] == "Nothing logged"
    assert e["planned"] > 0 and e["kcal_target"]
    assert after.isoformat() not in days
    # between plans the summary keeps the last plan's target
    assert page["summary"]["kcal_target"] == (mp.followed.kcal_target or None)

    # the day page shows that day's meals from the ended plan
    r = client_user.get("/api/v1/me/food/", {"date": gap.isoformat()})
    assert r.status_code == 200 and r.json()["meals"], r.content
    assert client_user.get("/api/v1/me/food/", {"date": after.isoformat()}).json()["meals"] == []


def test_logged_day_keeps_its_numbers(client_user):
    riya, today = _riya(), timezone.localdate()
    day = today - timedelta(days=3)
    FoodLogEntry.objects.filter(client=riya, date=day).delete()
    FoodLogEntry.objects.create(client=riya, date=day, meal_name="Snack", name="Banana", quantity=1,
                                unit_name="piece", kcal=105, protein=1, carbs=27, fat=0, source="off_plan")
    days, _ = _meal_entries(client_user)
    e = days[day.isoformat()]
    assert e["not_logged"] is False and e["kcal"] == 105 and e["foods"] == 1


def test_home_says_when_the_next_plan_starts(client_user):
    """Probid 19 Dec: a plan assigned for later shows "Your plan starts …" on Home, not "Plan not assigned"."""
    from apps.packages.models import ClientPackage
    from apps.training.models import AssignmentStatus, ProgramAssignment

    riya, today = _riya(), timezone.localdate()
    ClientPackage.objects.filter(client=riya).delete()
    pa = ProgramAssignment.objects.filter(client=riya, status=AssignmentStatus.ACTIVE).first()
    assert pa is not None
    assert client_user.get("/api/v1/me/home/").json()["package_starts"] is None
    pa.status, pa.end_date = AssignmentStatus.ENDED, today - timedelta(days=1)
    pa.save()
    later = today + timedelta(days=(7 - today.weekday()) or 7)
    ProgramAssignment.objects.create(client=riya, program=pa.program, start_date=later, status=AssignmentStatus.UP_NEXT)
    ps = client_user.get("/api/v1/me/home/").json()["package_starts"]
    assert ps and ps["start_date"] == later.isoformat() and ps["name"] == pa.program.name
    # Train says the same (AK 7)
    tr = client_user.get("/api/v1/me/train/").json()
    assert tr["program"] is None and tr["plan_starts"]["start_date"] == later.isoformat()


def test_food_says_when_the_next_meal_plan_starts(client_user):
    """AK 7: no meal plan today but one up next → Food's plan_starts; a running plan → none."""
    from apps.nutrition.models import MealPlanAssignment
    from apps.packages.models import ClientPackage

    riya, today = _riya(), timezone.localdate()
    ClientPackage.objects.filter(client=riya).delete()
    assert client_user.get("/api/v1/me/food/").json()["plan_starts"] is None
    ma = MealPlanAssignment.objects.filter(client=riya, status="active").first()
    ma.status, ma.end_date = "ended", today - timedelta(days=1)
    ma.save()
    later = today + timedelta(days=(7 - today.weekday()) or 7)
    MealPlanAssignment.objects.create(client=riya, plan=ma.plan, start_date=later, status="up_next")
    j = client_user.get("/api/v1/me/food/").json()
    assert j["plan"] is None and j["plan_starts"] == {"name": ma.plan.name, "start_date": later.isoformat(), "weeks": None}


def test_checkins_stop_when_no_plan_runs_even_if_turned_on(db):
    """Probid 19 Dec: package / plan ended = daily and weekly check-ins stop, also when the coach turned them on.
    The switch keeps the coach's pick and says when they start again."""
    from apps.clients import toggles
    from apps.nutrition.models import MealPlanAssignment
    from apps.training.models import AssignmentStatus, ProgramAssignment

    riya, today = _riya(), timezone.localdate()
    cp = riya.client_profile
    cp.daily_checkin = cp.weekly_checkin = True
    cp.save()
    assert toggles.daily_on(riya) and toggles.weekly_on(riya)
    ProgramAssignment.objects.filter(client=riya, status=AssignmentStatus.ACTIVE).update(
        status=AssignmentStatus.ENDED, end_date=today - timedelta(days=1))
    MealPlanAssignment.objects.filter(client=riya, status="active").update(status="ended",
                                                                         end_date=today - timedelta(days=1))
    assert not toggles.daily_on(riya) and not toggles.weekly_on(riya)
    st = toggles.state(riya)
    assert st["weekly_checkin"] is True and st["weekly_checkin_set"] is True and st["has_plan"] is False
    cp.weekly_checkin = False
    cp.save()
    assert toggles.state(riya)["weekly_checkin"] is False
