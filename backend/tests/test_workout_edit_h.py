"""Tracker H (Probid 18 Nov): edit a finished workout (versions, recalculation, coach sees it) and log yesterday's
missed workout afterwards."""
from datetime import timedelta

from django.utils import timezone

from apps.training.models import Exercise, WorkoutEdit, WorkoutLog
from apps.training.services import edit_window_start

W = "/api/v1/me/workouts/"


def _finished(c, rows):
    WorkoutLog.objects.filter(client__email="riya@example.com", status="in_progress").delete()
    r = c.post(W, {"name": "Edit H"}, format="json")
    wid = r.json()["id"]
    r = c.put(f"{W}{wid}/state/", {"sets": rows}, format="json")
    assert r.status_code == 200, r.content
    r = c.post(f"{W}{wid}/finish/", {"duration_seconds": 1800}, format="json")
    assert r.status_code == 200, r.content
    return r.json()


def _rdl():
    return str(Exercise.objects.get(name="Romanian Deadlift", is_builtin=True).id)


def test_edit_sets_and_time_makes_a_version(client_user):
    e = _rdl()
    w = _finished(client_user, [
        {"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8, "done": True},
        {"key": "b", "exercise": e, "set_number": 2, "weight_kg": "60", "reps": 8, "done": True},
    ])
    end = timezone.now() - timedelta(minutes=5)
    start = end - timedelta(minutes=50)
    sets = [{"id": s["id"], "exercise": e, "set_number": s["set_number"], "weight_kg": "65", "reps": 8}
            for s in w["sets"]]
    sets.append({"key": "new", "exercise": e, "set_number": 3, "weight_kg": "50", "reps": 10, "set_type": "drop",
                 "rest_seconds": 60})
    r = client_user.put(f"{W}{w['id']}/edit/", {"started_at": start.isoformat(), "finished_at": end.isoformat(),
                                               "sets": sets}, format="json")
    assert r.status_code == 200, r.content
    d = r.json()
    assert d["duration_seconds"] == 3000 and d["sets_done"] == 3
    assert {float(s["weight_kg"]) for s in d["sets"]} == {65.0, 50.0}
    # 65×8 + 65×8 + 50×10: volume worked out again from the new values
    assert sum(s["volume"] for s in d["sets"]) == 520 + 520 + 500
    new = next(s for s in d["sets"] if s["set_number"] == 3)
    assert new["set_type"] == "drop" and new["rest_seconds"] == 60
    assert d["edits"][0]["number"] == 1
    ch = d["edits"][0]["changes"]
    # M73 (Probid 1 Dec): every change old → new
    assert any(c.startswith("Time: ") and " → " in c for c in ch)
    assert "Romanian Deadlift: 2 → 3 sets (added Drop 50 kg × 10)" in ch
    assert "Romanian Deadlift set 1: 60 kg × 8 → 65 kg × 8" in ch
    # the old values are kept as the earlier version
    ed = WorkoutEdit.objects.get(workout_id=w["id"])
    assert {float(s["weight_kg"]) for s in ed.before["sets"]} == {60.0}
    # the history row says it was edited
    rows = client_user.get(W).json()["results"]
    assert next(x for x in rows if x["id"] == w["id"])["edited"] == 1


def test_edit_without_time_change_keeps_the_time(client_user):
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8,
                                 "done": True}])
    wl = WorkoutLog.objects.get(id=w["id"])
    start = wl.finished_at - timedelta(seconds=wl.duration_seconds)
    r = client_user.put(f"{W}{w['id']}/edit/", {
        "started_at": start.isoformat(), "finished_at": wl.finished_at.isoformat(),
        "sets": [{"id": w["sets"][0]["id"], "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 9}]},
        format="json")
    assert r.status_code == 200, r.content
    assert r.json()["duration_seconds"] == 1800
    assert r.json()["edits"][0]["changes"] == ["Romanian Deadlift set 1: 60 kg × 8 → 60 kg × 9"]


def test_bad_times_and_open_workouts_are_refused(client_user):
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8,
                                 "done": True}])
    now = timezone.now()
    for start, end in ((now - timedelta(minutes=10), now - timedelta(minutes=20)),
                       (now - timedelta(minutes=10), now + timedelta(hours=1))):
        r = client_user.put(f"{W}{w['id']}/edit/", {"started_at": start.isoformat(), "finished_at": end.isoformat(),
                                                   "sets": []}, format="json")
        assert r.status_code == 400 and "error" in r.json()
    live = client_user.post(W, {"name": "Running"}, format="json").json()["id"]
    r = client_user.put(f"{W}{live}/edit/", {"started_at": (now - timedelta(hours=1)).isoformat(),
                                            "finished_at": now.isoformat(), "sets": []}, format="json")
    assert r.status_code == 404


def test_log_yesterday_only(client_user):
    e = _rdl()
    y = timezone.localdate() - timedelta(days=1)
    # the demo seed may already hold a workout on yesterday (one workout a day): clear it so the test does not
    # depend on the weekday it runs on
    WorkoutLog.objects.filter(client__email="riya@example.com", date=y).delete()
    start = timezone.make_aware(timezone.datetime(y.year, y.month, y.day, 18, 0))
    body = {"date": y.isoformat(), "name": "Missed", "started_at": start.isoformat(),
            "finished_at": (start + timedelta(minutes=40)).isoformat(),
            "sets": [{"key": "p1", "exercise": e, "set_number": 1, "weight_kg": "40", "reps": 10}]}
    r = client_user.post(f"{W}past/", body, format="json")
    assert r.status_code == 201, r.content
    d = r.json()
    assert d["status"] == "completed" and d["date"] == y.isoformat() and d["duration_seconds"] == 2400
    assert d["sets_done"] == 1
    # days before this week (on a Monday: before last Sunday) can not be logged afterwards (Probid 5 Dec)
    old = edit_window_start() - timedelta(days=1)
    r = client_user.post(f"{W}past/", {**body, "date": old.isoformat()}, format="json")
    assert r.status_code == 400
    # the start must be on that day
    r = client_user.post(f"{W}past/", {**body, "name": "Again", "started_at": timezone.now().isoformat()},
                         format="json")
    assert r.status_code == 400


def test_coach_sees_the_edit(client_user, trainer):
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8,
                                 "done": True}])
    wl = WorkoutLog.objects.get(id=w["id"])
    client_user.put(f"{W}{w['id']}/edit/", {
        "started_at": (wl.finished_at - timedelta(seconds=wl.duration_seconds)).isoformat(),
        "finished_at": wl.finished_at.isoformat(), "sets": []}, format="json")
    r = trainer.get(f"/api/v1/clients/{wl.client_id}/workouts/{wl.id}/")
    assert r.status_code == 200, r.content
    assert r.json()["edits"][0]["changes"] == ["Romanian Deadlift: removed (1 set)"]


def test_older_workouts_can_not_be_edited(client_user):
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8,
                                 "done": True}])
    old = edit_window_start() - timedelta(days=1)
    WorkoutLog.objects.filter(id=w["id"]).update(date=old)
    start = timezone.make_aware(timezone.datetime(old.year, old.month, old.day, 18, 0))
    r = client_user.put(f"{W}{w['id']}/edit/", {"started_at": start.isoformat(),
                                               "finished_at": (start + timedelta(minutes=30)).isoformat(),
                                               "sets": []}, format="json")
    assert r.status_code == 400


def test_edit_page_gets_previous_and_history_card(client_user):
    e = _rdl()
    _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "50", "reps": 8, "done": True}])
    w = _finished(client_user, [{"key": "b", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 6, "done": True}])
    r = client_user.get(f"{W}{w['id']}/edit/")
    assert r.status_code == 200, r.content
    d = r.json()
    assert d["workout"]["id"] == w["id"]
    # PREVIOUS = the workout before this one, never itself
    assert float(d["previous"][e][0]["weight_kg"]) == 50.0
    row = next(x for x in client_user.get(W).json()["results"] if x["id"] == w["id"])
    assert row["summary"] == [{"name": "Romanian Deadlift", "sets": 1, "best": "60 kg × 6"}]
    assert row["volume"] == 360 and row["started_at"]


def test_delete_a_workout_logged_by_mistake(client_user):
    """Probid 26 Nov: Edit page → Delete this workout. It leaves history, the version keeps what it was."""
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8, "done": True}])
    r = client_user.post(f"{W}{w['id']}/remove/")
    assert r.status_code == 204, r.content
    wl = WorkoutLog.objects.get(id=w["id"])
    assert wl.status == "discarded" and not wl.sets.exists()
    assert WorkoutEdit.objects.filter(workout=wl, changes=["Workout deleted"]).exists()
    assert client_user.post(f"{W}{w['id']}/remove/").status_code == 404  # gone already


def test_an_old_workout_cannot_be_deleted(client_user):
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8, "done": True}])
    WorkoutLog.objects.filter(id=w["id"]).update(date=edit_window_start() - timedelta(days=1))
    assert client_user.post(f"{W}{w['id']}/remove/").status_code == 400


def test_edit_window_is_this_week_and_last_sunday_on_monday():
    """Probid 5 Dec: any day of the current week (Mon-Sun); on a Monday only yesterday (last Sunday) too."""
    from datetime import date

    mon, tue, thu, sun = date(2026, 11, 30), date(2026, 12, 1), date(2026, 12, 3), date(2026, 12, 6)
    assert edit_window_start(mon) == date(2026, 11, 29)  # Monday: last Sunday, not the whole past week
    assert edit_window_start(tue) == mon
    assert edit_window_start(thu) == mon
    assert edit_window_start(sun) == mon


def test_a_set_added_on_a_later_day_keeps_that_day(client_user):
    """Probid 5 Dec: a past day edited later shows on which day a set was typed in (logged_on)."""
    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8,
                                 "done": True}])
    today = timezone.localdate()
    first = w["sets"][0]
    assert first["logged_on"] == today.isoformat()
    # pretend the first set was typed in two days ago (same week or not, the rule is about the day typed in)
    from apps.training.models import SetLog
    SetLog.objects.filter(id=first["id"]).update(logged_on=today - timedelta(days=2))
    wl = WorkoutLog.objects.get(id=w["id"])
    start = wl.finished_at - timedelta(seconds=wl.duration_seconds)
    r = client_user.put(f"{W}{w['id']}/edit/", {
        "started_at": start.isoformat(), "finished_at": wl.finished_at.isoformat(),
        "sets": [{"id": first["id"], "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8},
                 {"key": "late", "exercise": e, "set_number": 2, "weight_kg": "50", "reps": 10}]}, format="json")
    assert r.status_code == 200, r.content
    by = {s["set_number"]: s for s in r.json()["sets"]}
    assert by[1]["logged_on"] == (today - timedelta(days=2)).isoformat()  # not changed: keeps its day
    assert by[2]["logged_on"] == today.isoformat()  # added now: today
