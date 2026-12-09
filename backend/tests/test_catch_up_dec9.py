"""Vimal 9 Dec 2026: a missed workout of THIS week can be done on a later day. It is logged on the day it was
really done (history shows that date) and the planned day counts as done, not missed; last week stays as it was."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, program_day_for
from apps.training import services
from apps.training.models import WorkoutLog


def _riya():
    return User.objects.get(email="riya@example.com")


@pytest.fixture
def setup(client_user, monkeypatch):
    """A fake "today" (not a Monday) whose day before is a planned workout day of the same week, nothing logged."""
    u = _riya()
    real = timezone.localdate()
    for off in range(-20, 21):
        d = real + timedelta(days=off)
        if d.weekday() == 0:
            continue
        pa = active_program(u, d - timedelta(days=1))
        pd = program_day_for(pa, d - timedelta(days=1)) if pa else None
        if pd is not None and pd.has_workout and pd.exercises.exists():
            break
    else:
        pytest.skip("no planned workout day in the demo program around today")
    monkeypatch.setattr(timezone, "localdate", lambda *a, **k: d)
    WorkoutLog.objects.filter(client=u).filter(date__gte=d - timedelta(days=7)).delete()
    return client_user, u, d, pd


def _finish(c, wid):
    r = c.post(f"/api/v1/me/workouts/{wid}/finish/", {"duration_seconds": 1200}, format="json")
    assert r.status_code == 200, r.content


def test_missed_day_done_today_counts_for_that_day(setup):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    t = c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()
    assert t["can_catch_up"] is True and t["completed_today"] is None
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    assert r.status_code == 201, r.content
    wid = r.json()["id"]
    assert r.json()["date"] == today.isoformat() and r.json()["for_date"] == yday.isoformat()
    _finish(c, wid)
    wl = WorkoutLog.objects.get(id=wid)
    assert wl.date == today and wl.for_date == yday  # history shows the day it was done
    t = c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()
    assert t["completed_today"]["id"] == wid and t["can_catch_up"] is False
    assert yday in services.done_days(u, yday, today) and today not in services.done_days(u, today, today)
    strip = {s["date"]: s for s in c.get("/api/v1/me/train/").json()["strip"]}
    assert strip[yday.isoformat()]["done"] is True
    # today's own card is not marked done by it
    tt = c.get("/api/v1/me/train/").json()
    assert not tt["completed_today"] or tt["completed_today"]["id"] != wid
    # but it says which earlier day was done today
    assert [x["id"] for x in tt["caught_up"]] == [wid] and tt["caught_up"][0]["for_date"] == yday.isoformat()


def test_catch_up_refuses_last_week_another_days_workout_and_twice(setup):
    c, u, today, pd = setup
    monday = today - timedelta(days=today.weekday())
    last_week = monday - timedelta(days=1)
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": last_week.isoformat()}, format="json")
    assert r.status_code == 400 and "for_date" in r.json()["error"]["fields"]
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": today.isoformat()}, format="json")
    assert r.status_code == 400  # today is not a missed day
    yday = today - timedelta(days=1)
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _finish(c, r.json()["id"])
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    assert r.status_code == 400  # already done


def test_staff_log_shows_real_date_and_no_missed_row(setup, trainer):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _finish(c, r.json()["id"])
    rows = trainer.get(f"/api/v1/clients/{u.id}/workouts/", {"range": "7d"}).json()
    rows = rows.get("results", rows)
    mine = [x for x in rows if x.get("id") == r.json()["id"]]
    assert mine and mine[0]["date"] == today.isoformat() and mine[0]["for_date"] == yday.isoformat()
    assert not [x for x in rows if x["status"] == "missed" and x["date"] == yday.isoformat()]
