"""Probid 23 Dec 2026: planned exercises left undone in a finished workout can be logged later, as their own log on
the day they are done ("Remaining" → Log now). The earlier log stays as it was; the rest counts for the same planned
day and never as a workout of the day it was done on. The Start sheet from Remaining shows the day's own workout."""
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
    """A fake "today" (not a Monday) whose day before has a planned workout of 2+ exercises, nothing logged."""
    u = _riya()
    real = timezone.localdate()
    for off in range(-20, 21):
        d = real + timedelta(days=off)
        if d.weekday() == 0:
            continue
        pa = active_program(u, d - timedelta(days=1))
        pd = program_day_for(pa, d - timedelta(days=1)) if pa else None
        if pd is not None and pd.has_workout and pd.exercises.count() >= 2:
            break
    else:
        pytest.skip("no planned workout day with 2 exercises in the demo program around today")
    monkeypatch.setattr(timezone, "localdate", lambda *a, **k: d)
    WorkoutLog.objects.filter(client=u).filter(date__gte=d - timedelta(days=14)).delete()
    return client_user, u, d, pd


def _done_on(u, pd, day, keep=1):
    """Yesterday's workout finished on its own day with only the first [keep] exercises ticked."""
    wl, _ = services.start_workout(u, program_day=pd)
    rows = list(pd.exercises.all())
    for s in wl.sets.all():
        if s.program_exercise_id in {e.id for e in rows[:keep]}:
            s.done, s.reps, s.weight_kg, s.done_at = True, 8, 20, timezone.now()
            s.save()
    services.finish_workout(wl, effort=6)
    WorkoutLog.objects.filter(id=wl.id).update(date=day)
    wl.refresh_from_db()
    return wl, rows


def _tick_all(wid):
    SetLog.objects.filter(workout_id=wid).update(done=True, reps=10, weight_kg=25, done_at=timezone.now())


def test_left_exercises_on_card_and_edit_then_logged_as_their_own_log(setup):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    parent, rows = _done_on(u, pd, yday)
    left_ids = {e.id for e in rows[1:]}

    t = c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()
    assert t["left"] == {"workout": str(parent.id), "count": len(rows) - 1, "can_log": True}
    assert {e["id"] for e in t["exercises"] if e["left"]} == left_ids
    assert t["parts"] == []
    e = c.get(f"/api/v1/me/workouts/{parent.id}/edit/").json()["workout"]
    assert {x["program_exercise"] for x in e["remaining"]["exercises"]} == left_ids
    assert e["remaining"]["can_log"] is True and e["parts"] == []

    # the logger's plan: only the left exercises
    p = c.get("/api/v1/me/train/", {"part": str(parent.id)}).json()
    assert {x["id"] for x in p["exercises"]} == left_ids and p["day"]["id"] == pd.id

    r = c.post("/api/v1/me/workouts/", {"part_of": str(parent.id)}, format="json")
    assert r.status_code == 201, r.content
    part = r.json()
    assert part["date"] == today.isoformat() and part["for_date"] == yday.isoformat()
    assert part["part_of"]["id"] == str(parent.id)
    assert {s["program_exercise"] for s in part["sets"]} == left_ids
    # reopened from the mini bar: the logger gets that workout's exercises, not today's plan
    w = c.get("/api/v1/me/train/", {"workout": part["id"]}).json()
    assert {x["id"] for x in w["exercises"]} == left_ids and w["in_progress"]["part_of"] == str(parent.id)
    _tick_all(part["id"])
    assert c.post(f"/api/v1/me/workouts/{part['id']}/finish/", {"duration_seconds": 600}, format="json").status_code == 200

    # the earlier log is as it was; the rest is its own log on today, counted for yesterday
    parent.refresh_from_db()
    assert parent.date == yday and parent.sets.filter(program_exercise_id__in=left_ids).count() == 0
    t = c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()
    assert t["left"] is None and len(t["parts"]) == 1 and t["parts"][0]["date"] == today.isoformat()
    assert all(x["done_on"] == today.isoformat() for x in t["exercises"] if x["id"] in left_ids)
    assert all(x["sets_done"] > 0 for x in t["exercises"])
    e = c.get(f"/api/v1/me/workouts/{parent.id}/edit/").json()["workout"]
    assert e["remaining"]["exercises"] == [] and [x["id"] for x in e["parts"]] == [part["id"]]
    assert {x["name"] for x in e["parts"][0]["summary"]} == {r.exercise.name for r in rows[1:]}
    hist = c.get("/api/v1/me/workouts/").json()
    hist = hist.get("results", hist)
    assert [x["part_of"] for x in hist if x["id"] == part["id"]] == [str(parent.id)]

    # not a workout of today: one a day is still free, no tick on today in the strip, today's card is its own
    assert services.worked_on(u, today) is False
    tt = c.get("/api/v1/me/train/").json()
    assert tt["today_done"] is False and tt["completed_today"] is None and tt["done_for"] is None
    strip = {s["date"]: s for s in tt["strip"]}
    assert strip[today.isoformat()]["done"] is False and strip[yday.isoformat()]["done"] is True


def test_staff_see_the_rest_as_its_own_row(setup, trainer):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    parent, _ = _done_on(u, pd, yday)
    part = c.post("/api/v1/me/workouts/", {"part_of": str(parent.id)}, format="json").json()
    _tick_all(part["id"])
    c.post(f"/api/v1/me/workouts/{part['id']}/finish/", {"duration_seconds": 600}, format="json")
    rows = trainer.get(f"/api/v1/clients/{u.id}/workouts/", {"range": "7d"}).json()
    rows = rows.get("results", rows)
    mine = {x["id"]: x for x in rows if x.get("id")}
    assert mine[part["id"]]["part_of"] == str(parent.id) and mine[part["id"]]["date"] == today.isoformat()
    assert mine[str(parent.id)]["part_of"] is None and mine[str(parent.id)]["date"] == yday.isoformat()


def test_rest_refused_when_nothing_left_last_week_or_not_mine(setup, trainer):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    full, _ = _done_on(u, pd, yday, keep=99)
    r = c.post("/api/v1/me/workouts/", {"part_of": str(full.id)}, format="json")
    assert r.status_code == 400 and "part_of" in r.json()["error"]["fields"]
    assert c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()["left"] is None
    # a workout of last week: its left exercises stay as they were (nothing carries to the next week)
    monday = today - timedelta(days=today.weekday())
    WorkoutLog.objects.filter(id=full.id).delete()
    old, _ = _done_on(u, pd, monday - timedelta(days=2))
    r = c.post("/api/v1/me/workouts/", {"part_of": str(old.id)}, format="json")
    assert r.status_code == 400
    # someone else's workout, or a bad id
    other = User.objects.filter(role="client").exclude(id=u.id).first()
    theirs = WorkoutLog.objects.create(client=other, program_day=pd, name="x", status="completed", date=yday)
    for bad in (str(theirs.id), "not-an-id"):
        r = c.post("/api/v1/me/workouts/", {"part_of": bad}, format="json")
        assert r.status_code == 400
        assert c.get("/api/v1/me/train/", {"part": bad}).status_code == 400


def test_running_workout_blocks_log_now_and_is_returned(setup):
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    parent, _ = _done_on(u, pd, yday)
    live, _ = services.start_workout(u, name="Free")
    assert c.get("/api/v1/me/train/", {"date": yday.isoformat()}).json()["left"]["can_log"] is False
    r = c.post("/api/v1/me/workouts/", {"part_of": str(parent.id)}, format="json")
    assert r.status_code == 200 and r.json()["id"] == str(live.id)
    assert WorkoutLog.objects.filter(part_of=parent).count() == 0


def test_start_sheet_from_remaining_shows_the_days_own_workout(setup):
    """Probid 23 Dec: yesterday's workout done today; today's card shows it, but Start as today for today's own one
    (from Remaining) must show today's own plan, not yesterday's."""
    c, u, today, pd = setup
    yday = today - timedelta(days=1)
    r = c.post("/api/v1/me/workouts/", {"program_day": pd.id, "for_date": yday.isoformat()}, format="json")
    _tick_all(r.json()["id"])
    c.post(f"/api/v1/me/workouts/{r.json()['id']}/finish/", {"duration_seconds": 600}, format="json")
    t = c.get("/api/v1/me/train/", {"date": today.isoformat()}).json()
    assert t["day"]["id"] == pd.id  # the card: yesterday's workout, done today
    own = program_day_for(active_program(u, today), today)
    o = c.get("/api/v1/me/train/", {"date": today.isoformat(), "own": "1"}).json()
    assert (o["day"] or {}).get("id") == (own.id if own else None)


def test_whole_workouts_count_leaves_out_the_rest_logged_later(setup):
    """Probid 25 Dec: the finish page's "your 13th workout" counts whole workouts only (`whole=1`); the list itself
    (Workout history) still shows the rest logged later."""
    c, u, today, pd = setup
    parent, _ = _done_on(u, pd, today - timedelta(days=1))
    part = c.post("/api/v1/me/workouts/", {"part_of": str(parent.id)}, format="json").json()
    _tick_all(part["id"])
    services.finish_workout(WorkoutLog.objects.get(id=part["id"]), effort=5)
    all_ids = {r["id"] for r in c.get("/api/v1/me/workouts/").json()["results"]}
    assert {str(parent.id), part["id"]} <= all_ids
    whole = c.get("/api/v1/me/workouts/", {"whole": "1"}).json()
    assert part["id"] not in {r["id"] for r in whole["results"]}
    assert whole["count"] == c.get("/api/v1/me/workouts/").json()["count"] - 1


def test_finish_refused_with_no_set_ticked(setup):
    """Probid 27 Dec: a workout is finished only with at least one set ticked; with none it can only be cancelled."""
    c, u, today, pd = setup
    wl, _ = services.start_workout(u, program_day=pd)
    r = c.post(f"/api/v1/me/workouts/{wl.id}/finish/", {"duration_seconds": 60}, format="json")
    assert r.status_code == 400 and "sets" in r.json()["error"]["fields"]
    wl.refresh_from_db()
    assert wl.status == WorkoutLog.Status.IN_PROGRESS
    s = wl.sets.first()
    s.done, s.reps, s.weight_kg, s.done_at = True, 8, 20, timezone.now()
    s.save()
    assert c.post(f"/api/v1/me/workouts/{wl.id}/finish/", {"duration_seconds": 60}, format="json").status_code == 200
