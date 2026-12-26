"""Probid 26 Dec 2026: a remaining workout of this week (missed, done that day but not logged) can be logged on its
own day, started today, or logged on another day before today of this week ("Wednesday's workout done on
Thursday"). Logged on another day it counts for its own day (`for_date`), like a catch-up; one workout a day."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, program_day_for
from apps.training import services
from apps.training.models import WorkoutLog

W = "/api/v1/me/workouts/"


def _riya():
    return User.objects.get(email="riya@example.com")


@pytest.fixture
def setup(client_user, monkeypatch):
    """A fake "today" (Wednesday or later) whose day two days back is a planned workout day of the same week."""
    u = _riya()
    real = timezone.localdate()
    for off in range(-21, 22):
        d = real + timedelta(days=off)
        if d.weekday() < 2:
            continue
        miss = d - timedelta(days=2)
        pa = active_program(u, miss)
        pd = program_day_for(pa, miss) if pa else None
        if pd is not None and pd.has_workout and pd.exercises.exists():
            break
    else:
        pytest.skip("no planned workout day in the demo program around today")
    real_localdate = timezone.localdate
    # only "today" is faked; a given time keeps its own date (the start / end checks)
    monkeypatch.setattr(timezone, "localdate", lambda value=None, *a, **k: d if value is None else real_localdate(value, *a, **k))
    WorkoutLog.objects.filter(client=u).filter(date__gte=d - timedelta(days=14)).delete()
    return client_user, u, d, miss, pd


def _body(day, pd, **extra):
    start = timezone.make_aware(timezone.datetime(day.year, day.month, day.day, 18, 0))
    e = pd.exercises.first()
    return {"date": day.isoformat(), "program_day": pd.id, "name": pd.title, "started_at": start.isoformat(),
            "finished_at": (start + timedelta(minutes=45)).isoformat(),
            "sets": [{"key": "a", "exercise": str(e.exercise_id), "program_exercise": e.id, "set_number": 1,
                      "weight_kg": "20", "reps": 10}], **extra}


def test_remaining_lists_the_free_days_before_today(setup):
    c, u, today, miss, pd = setup
    j = c.get("/api/v1/me/train/remaining/").json()
    monday = today - timedelta(days=today.weekday())
    free = [(monday + timedelta(days=i)).isoformat() for i in range((today - monday).days)]
    assert j["log_days"] == free
    assert miss.isoformat() in {x["date"] for x in j["items"]}


def test_log_on_another_day_counts_for_its_own_day(setup):
    c, u, today, miss, pd = setup
    other = miss + timedelta(days=1)  # "Wednesday's workout, done on Thursday"
    r = c.post(f"{W}past/", _body(other, pd, for_date=miss.isoformat()), format="json")
    assert r.status_code == 201, r.content
    d = r.json()
    assert d["date"] == other.isoformat() and d["for_date"] == miss.isoformat() and d["status"] == "completed"
    assert miss in services.done_days(u, miss, miss) and other not in services.done_days(u, other, other)
    j = c.get("/api/v1/me/train/remaining/").json()
    assert miss.isoformat() not in {x["date"] for x in j["items"]}  # out of Remaining
    assert other.isoformat() not in j["log_days"]  # one workout a day: that day is taken now
    week = {x["date"]: x for x in services.week_status(u)["days"]}
    assert week[other]["status"] == "done_for" and week[miss]["status"] == "moved"
    # the same workout again, or another one on that day: refused
    r = c.post(f"{W}past/", _body(other - timedelta(days=0), pd, for_date=miss.isoformat()), format="json")
    assert r.status_code == 400
    r = c.post(f"{W}past/", _body(miss, pd), format="json")
    assert r.status_code == 400  # its workout is done already (on Thursday)


def test_log_on_its_own_day_still_works(setup):
    c, u, today, miss, pd = setup
    r = c.post(f"{W}past/", _body(miss, pd, for_date=miss.isoformat()), format="json")
    assert r.status_code == 201, r.content
    assert r.json()["date"] == miss.isoformat() and r.json()["for_date"] is None


def test_log_on_another_day_refuses_wrong_workout_today_and_last_week(setup):
    c, u, today, miss, pd = setup
    other = miss + timedelta(days=1)
    # the program day is not the one planned on for_date
    wrong = (pd.week.days.exclude(id=pd.id).filter(exercises__isnull=False).first())
    if wrong is not None:
        r = c.post(f"{W}past/", _body(other, wrong, for_date=miss.isoformat()), format="json")
        assert r.status_code == 400 and "program_day" in r.json()["error"]["fields"]
    # today goes through the logger (Start as today), never past/
    r = c.post(f"{W}past/", _body(today, pd, for_date=miss.isoformat()), format="json")
    assert r.status_code == 400 and "date" in r.json()["error"]["fields"]
    # a day of last week, for this week's workout: refused
    monday = today - timedelta(days=today.weekday())
    r = c.post(f"{W}past/", _body(monday - timedelta(days=1), pd, for_date=miss.isoformat()), format="json")
    assert r.status_code == 400
    # last week's workout: refused
    r = c.post(f"{W}past/", _body(other, pd, for_date=(monday - timedelta(days=1)).isoformat()), format="json")
    assert r.status_code == 400


def test_one_workout_a_day_for_a_day_logged_afterwards(setup):
    c, u, today, miss, pd = setup
    other = miss + timedelta(days=1)
    wl, _ = services.start_workout(u, name="Free")
    services.finish_workout(wl, effort=5)
    WorkoutLog.objects.filter(id=wl.id).update(date=other)
    r = c.post(f"{W}past/", _body(other, pd, for_date=miss.isoformat()), format="json")
    assert r.status_code == 400 and "date" in r.json()["error"]["fields"]
    assert other.isoformat() not in c.get("/api/v1/me/train/remaining/").json()["log_days"]
