"""Probid 1 Jan 2027: Thursday was a rest day and today's (Friday's) workout was done on it. A free day of this week
before today (rest or missed) lists the other workouts of the week that can be logged on it (`log_here`), today's
own included, and Remaining lists today's own workout too, so it can be logged on an earlier free day. Each counts
for its own day (`for_date`); one workout a day."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, program_day_for
from apps.training import services
from apps.training.models import WorkoutLog

W = "/api/v1/me/workouts/"


@pytest.fixture
def setup(client_user, monkeypatch):
    """A fake "today" (Tuesday or later) that has its own planned workout."""
    u = User.objects.get(email="riya@example.com")
    real = timezone.localdate()
    for off in range(-21, 22):
        d = real + timedelta(days=off)
        if d.weekday() < 1:
            continue
        pd = program_day_for(active_program(u, d), d) if active_program(u, d) else None
        if pd is not None and pd.has_workout and pd.exercises.exists():
            break
    else:
        pytest.skip("no planned workout day in the demo program around today")
    real_localdate = timezone.localdate
    monkeypatch.setattr(timezone, "localdate", lambda value=None, *a, **k: d if value is None else real_localdate(value, *a, **k))
    WorkoutLog.objects.filter(client=u).filter(date__gte=d - timedelta(days=14)).delete()
    return client_user, u, d, d - timedelta(days=1), pd


def _body(day, pd, **extra):
    start = timezone.make_aware(timezone.datetime(day.year, day.month, day.day, 18, 0))
    e = pd.exercises.first()
    return {"date": day.isoformat(), "program_day": pd.id, "name": pd.title, "started_at": start.isoformat(),
            "finished_at": (start + timedelta(minutes=45)).isoformat(),
            "sets": [{"key": "a", "exercise": str(e.exercise_id), "program_exercise": e.id, "set_number": 1,
                      "weight_kg": "20", "reps": 10}], **extra}


def test_remaining_lists_todays_own_workout(setup):
    c, u, today, free, pd = setup
    j = c.get("/api/v1/me/train/remaining/").json()
    mine = [x for x in j["items"] if x["date"] == today.isoformat()]
    assert mine and mine[0]["today"] is True and mine[0]["program_day"] == pd.id
    assert free.isoformat() in j["log_days"]


def test_free_day_lists_todays_workout_and_logs_it_there(setup):
    c, u, today, free, pd = setup
    j = c.get("/api/v1/me/train/", {"date": free.isoformat()}).json()
    here = {x["date"]: x for x in j["log_here"]}
    assert today.isoformat() in here and here[today.isoformat()]["program_day"] == pd.id
    assert here[today.isoformat()]["today"] is True
    assert free.isoformat() not in here  # never the day itself
    r = c.post(f"{W}past/", _body(free, pd, for_date=today.isoformat()), format="json")
    assert r.status_code == 201, r.content
    assert r.json()["for_date"] == today.isoformat()
    # today's own workout is done (on the earlier day): out of Remaining, today's card says where
    j = c.get("/api/v1/me/train/remaining/").json()
    assert today.isoformat() not in {x["date"] for x in j["items"]}
    assert free.isoformat() not in j["log_days"]
    t = c.get("/api/v1/me/train/").json()
    assert t["completed_today"] is not None and t["today_done"] is False  # today is still free for another one
    # the free day is taken now: nothing more to log on it
    assert c.get("/api/v1/me/train/", {"date": free.isoformat()}).json()["log_here"] == []
    r = c.post(f"{W}past/", _body(free, pd), format="json")
    assert r.status_code == 400


def test_nothing_to_log_here_on_today_a_later_day_or_while_running(setup):
    c, u, today, free, pd = setup
    assert c.get("/api/v1/me/train/").json()["log_here"] == []
    assert c.get("/api/v1/me/train/", {"date": (today + timedelta(days=1)).isoformat()}).json()["log_here"] == []
    WorkoutLog.objects.create(client=u, date=today, name="x", status="in_progress", started_at=timezone.now())
    assert c.get("/api/v1/me/train/", {"date": free.isoformat()}).json()["log_here"] == []
