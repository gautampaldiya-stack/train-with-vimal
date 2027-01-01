"""Vimal 9 Dec 2026: a missed workout of THIS week can be done on a later day. It is logged on the day it was
really done (history shows that date) and the planned day counts as done, not missed; last week stays as it was."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, program_day_for
from apps.training import services
from apps.training.models import SetLog, WorkoutLog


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
    # a workout is finished only with a ticked set (Probid 27 Dec)
    s = SetLog.objects.filter(workout_id=wid).first()
    if s is not None:
        SetLog.objects.filter(id=s.id).update(done=True, reps=8, weight_kg=20, done_at=timezone.now())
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
    assert strip[yday.isoformat()]["done"] is False  # its workout moved to today: no tick there (Probid 9 Dec)
    # Probid 9 Dec: today's card shows the workout done today (yesterday's), done; today is ticked in the strip
    tt = c.get("/api/v1/me/train/").json()
    assert tt["completed_today"]["id"] == wid and tt["done_for"] == yday.isoformat() and tt["day"]["id"] == pd.id
    assert tt["today_done"] is True and strip[today.isoformat()]["done"] is True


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
    assert r.status_code == 400  # already done (and today already has a workout)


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


def _other_day(u, today, later):
    """Another planned workout day of this week, later (or earlier) than today."""
    monday = today - timedelta(days=today.weekday())
    for i in range(7):
        d = monday + timedelta(days=i)
        if (d > today) if later else (d < today):
            pd = program_day_for(active_program(u, d), d)
            if pd is not None and pd.has_workout and pd.exercises.exists():
                return d, pd
    return None, None


def test_later_day_can_start_as_today_and_one_workout_a_day(setup, monkeypatch):
    c, u, today, pd = setup
    d, dpd = _other_day(u, today, later=True)
    if d is None:  # pick a fake today earlier in a week that still has a workout day after it
        real = today
        for off in range(-14, 15):
            t = real + timedelta(days=off)
            d, dpd = _other_day(u, t, later=True)
            if d is not None and t.weekday() > 0:
                today = t
                break
        else:
            pytest.skip("no later workout day in the demo program")
        monkeypatch.setattr(timezone, "localdate", lambda *a, **k: today)
        WorkoutLog.objects.filter(client=u).filter(date__gte=today - timedelta(days=7)).delete()
        pd = None
    t = c.get("/api/v1/me/train/", {"date": d.isoformat()}).json()
    assert t["can_catch_up"] is True
    r = c.post("/api/v1/me/workouts/", {"program_day": dpd.id, "for_date": d.isoformat()}, format="json")
    assert r.status_code == 201, r.content
    _finish(c, r.json()["id"])
    t = c.get("/api/v1/me/train/", {"date": d.isoformat()}).json()
    assert t["completed_today"]["id"] == r.json()["id"]  # "Done on <today>" on that later day
    # one a day: nothing else starts today, not yesterday's, not today's own (it went to Remaining)
    yday = today - timedelta(days=1)
    assert c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()["can_catch_up"] is False
    if pd is not None:
        r2 = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
        assert r2.status_code == 400
    _, own, _, _ = services.today_plan(u, today)
    if own is not None and own.has_workout:
        r3 = c.post("/api/v1/me/workouts/", {"program_day": own.id}, format="json")
        assert r3.status_code == 400


def test_remaining_lists_this_weeks_not_done_workouts(setup):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    j = c.get("/api/v1/me/train/remaining/").json()
    dates = [x["date"] for x in j["items"]]
    # today's own workout is listed too (D-137, Probid 1 Jan 2027: it can be logged on an earlier free day)
    assert yday.isoformat() in dates and j["today_done"] is False
    item = next(x for x in j["items"] if x["date"] == yday.isoformat())
    assert item["program_day"] == pd.id and item["past"] is True and item["exercises"] > 0
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _finish(c, r.json()["id"])
    j = c.get("/api/v1/me/train/remaining/").json()
    dates = [x["date"] for x in j["items"]]
    assert yday.isoformat() not in dates and j["today_done"] is True
    _, own, _, _ = services.today_plan(u, today)
    if own is not None and own.has_workout and own.exercises.exists():
        assert today.isoformat() in dates  # today's own was pushed to Remaining
    monday = today - timedelta(days=today.weekday())
    assert all(monday.isoformat() <= x <= (monday + timedelta(days=6)).isoformat() for x in dates)


def test_staff_week_shows_remaining_and_moved(setup, trainer, client_user):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _finish(c, r.json()["id"])
    j = trainer.get(f"/api/v1/clients/{u.id}/train/week/").json()
    assert j["moved"][0]["for_date"] == yday.isoformat() and j["moved"][0]["date"] == today.isoformat()
    assert j["done"] >= 1 and j["planned"] >= j["done"] and j["today_done"] is True
    assert yday.isoformat() not in [x["date"] for x in j["remaining"]]
    assert client_user.get(f"/api/v1/clients/{u.id}/train/week/").status_code in (403, 404)


def test_staff_week_days_show_what_was_done_on_each_date(setup, trainer):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _finish(c, r.json()["id"])
    days = {x["date"]: x for x in trainer.get(f"/api/v1/clients/{u.id}/train/week/").json()["days"]}
    assert len(days) == 7
    assert days[today.isoformat()]["status"] == "done_for" and days[today.isoformat()]["done_for"] == yday.isoformat()
    assert days[yday.isoformat()]["status"] == "moved" and days[yday.isoformat()]["done_on"] == today.isoformat()


def test_staff_past_week_shows_what_was_left_undone(setup, trainer):
    c, u, today, pd = setup
    last = today - timedelta(days=7)
    j = trainer.get(f"/api/v1/clients/{u.id}/train/week/", {"week": last.isoformat()}).json()
    assert j["past"] is True and len(j["days"]) == 7
    monday = today - timedelta(days=today.weekday())
    assert j["to"] < monday.isoformat()
    undone = [x["date"] for x in j["days"] if x["status"] == "not_done"]
    assert sorted(undone) == sorted(x["date"] for x in j["remaining"])
    # this week asked as ?week= stays the live week
    assert trainer.get(f"/api/v1/clients/{u.id}/train/week/", {"week": today.isoformat()}).json()["past"] is False


def test_train_page_carries_the_week_list(setup):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    w = c.get("/api/v1/me/train/").json()["this_week"]
    days = {x["date"]: x for x in w["days"]}
    assert len(days) == 7 and days[yday.isoformat()]["status"] == "missed"
    assert days[yday.isoformat()]["can_start"] is True and days[yday.isoformat()]["program_day"] == pd.id
    assert days[yday.isoformat()]["exercises"] > 0 and w["planned"] >= 1
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _finish(c, r.json()["id"])
    days = {x["date"]: x for x in c.get("/api/v1/me/train/").json()["this_week"]["days"]}
    assert days[yday.isoformat()]["status"] == "moved" and days[today.isoformat()]["status"] == "done_for"
    assert not any(x["can_start"] for x in days.values())  # one workout a day
