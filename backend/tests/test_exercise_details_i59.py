"""Tracker I59 (Probid 26 Nov): Exercise details, Overview / History / Records, client and staff see the same."""
from apps.accounts.models import User
from apps.training.models import Exercise, WorkoutLog

W = "/api/v1/me/workouts/"


def _workout(c, rows):
    WorkoutLog.objects.filter(client__email="riya@example.com", status="in_progress").delete()
    wid = c.post(W, {"name": "I59"}, format="json").json()["id"]
    assert c.put(f"{W}{wid}/state/", {"sets": rows}, format="json").status_code == 200
    assert c.post(f"{W}{wid}/finish/", {"duration_seconds": 1200}, format="json").status_code == 200
    return wid


def test_records_history_and_staff_view(client_user, trainer):
    ex = Exercise.objects.get(name="Romanian Deadlift", is_builtin=True)
    e = str(ex.id)
    _workout(client_user, [
        {"key": "w", "exercise": e, "set_number": 1, "weight_kg": "41", "reps": 10, "done": True, "set_type": "warmup"},
        {"key": "a", "exercise": e, "set_number": 2, "weight_kg": "60", "reps": 8, "done": True},
        {"key": "b", "exercise": e, "set_number": 3, "weight_kg": "70", "reps": 5, "done": True},
        {"key": "c", "exercise": e, "set_number": 4, "weight_kg": "60", "reps": 10, "done": True},
    ])
    r = client_user.get(f"{W}exercise-details/", {"exercise": e})
    assert r.status_code == 200, r.content
    d = r.json()
    rec = d["records"]
    assert d["exercise"]["name"] == "Romanian Deadlift" and d["times"] >= 1
    assert rec["heaviest"]["weight_kg"] >= 70
    by_w = {x["weight_kg"]: x["reps"] for x in rec["best_reps"]}
    assert by_w[60.0] >= 10 and 41.0 not in by_w  # warm-ups never count
    h = client_user.get(f"{W}exercise-history/", {"exercise": e}).json()["results"][0]
    assert h["volume"] == 60 * 8 + 70 * 5 + 60 * 10  # warm-up left out of volume
    riya = User.objects.get(email="riya@example.com")
    s = trainer.get(f"/api/v1/clients/{riya.id}/workouts/exercise-details/", {"exercise": e})
    assert s.status_code == 200 and s.json()["records"] == rec
    sh = trainer.get(f"/api/v1/clients/{riya.id}/workouts/exercise-history/", {"exercise": e}).json()["results"][0]
    assert sh["volume"] == h["volume"]


def test_accuracy_one_workout_same_numbers_everywhere(client_user, trainer):
    """Tracker I58: one workout with a warm-up, a bodyweight set (+10 kg), a drop set and real rests. Session volume,
    per-exercise totals, body weight and rest planned / actual are the same in the detail, History and staff view."""
    from datetime import timedelta

    from django.utils import timezone

    from apps.checkins.models import WeightLog

    riya = User.objects.get(email="riya@example.com")
    WeightLog.objects.update_or_create(client=riya, date=timezone.localdate(), defaults={"weight_kg": 72})
    rdl = str(Exercise.objects.get(name="Romanian Deadlift", is_builtin=True).id)
    pull = Exercise.objects.filter(log_type="weight_reps").exclude(id=rdl).first()
    pid = str(pull.id)
    t0 = timezone.now() - timedelta(minutes=30)
    wid = _workout(client_user, [
        {"key": "w", "exercise": rdl, "set_number": 1, "weight_kg": "40", "reps": 10, "done": True, "set_type": "warmup"},
        {"key": "a", "exercise": rdl, "set_number": 2, "weight_kg": "60", "reps": 8, "done": True,
         "rest_planned": 120, "rest_actual": 105, "done_at": t0.isoformat()},
        {"key": "d", "exercise": rdl, "set_number": 3, "weight_kg": "45", "reps": 10, "done": True, "set_type": "drop"},
        {"key": "b", "exercise": pid, "set_number": 1, "weight_kg": "10", "reps": 6, "done": True, "is_bodyweight": True},
        {"key": "x", "exercise": pid, "set_number": 2, "weight_kg": "10", "reps": 6, "done": False, "is_bodyweight": True},
    ])
    rdl_vol = 60 * 8 + 45 * 10            # warm-up never counts
    pull_vol = (72 + 10) * 6               # body weight that day + added load; the unticked set never counts
    d = client_user.get(f"{W}{wid}/").json()
    assert d["body_kg"] == 72.0
    a = next(s for s in d["sets"] if s["set_number"] == 2 and s["exercise"] == rdl)
    assert a["rest_planned"] == 120 and a["rest_actual"] == 105
    assert sum(s["volume"] for s in d["sets"] if s["exercise"] == rdl) == rdl_vol
    assert sum(s["volume"] for s in d["sets"] if s["exercise"] == pid) == pull_vol
    h = client_user.get(f"{W}exercise-history/", {"exercise": pid}).json()["results"][0]
    assert h["volume"] == pull_vol and h["body_kg"] == 72.0
    staff = trainer.get(f"/api/v1/clients/{riya.id}/workouts/{wid}/").json()
    assert staff["body_kg"] == 72.0
    assert sum(s["volume"] for s in staff["sets"]) == rdl_vol + pull_vol
    assert d["duration_seconds"] == 1200 == staff["duration_seconds"]


def test_series_and_best_by_reps(client_user):
    e = str(Exercise.objects.get(name="Romanian Deadlift", is_builtin=True).id)
    _workout(client_user, [
        {"key": "a", "exercise": e, "set_number": 1, "weight_kg": "80", "reps": 5, "done": True},
        {"key": "b", "exercise": e, "set_number": 2, "weight_kg": "70", "reps": 8, "done": True},
    ])
    d = client_user.get(f"{W}exercise-details/", {"exercise": e}).json()
    last = d["series"][-1]
    assert last["max_weight"] == 80.0 and last["best_reps"] == 8 and last["volume"] == 80 * 5 + 70 * 8
    assert last["e1rm"] == round(80 * (1 + 5 / 30), 1)
    by = {x["reps"]: x["weight_kg"] for x in d["records"]["by_reps"]}
    assert by[5] >= 80 and by[8] >= 70


def test_records_by_exercise_kind(client_user):
    """Probid 30 Nov (Strong): bodyweight exercises show added-weight records, timed ones show duration."""
    bw = Exercise.objects.filter(log_type="bodyweight_reps").first()
    tm = Exercise.objects.filter(log_type="time").first() or Exercise.objects.create(
        name="Plank test", muscle_group=bw.muscle_group, equipment=bw.equipment, log_type="time")
    b, t = str(bw.id), str(tm.id)
    _workout(client_user, [
        {"key": "a", "exercise": b, "set_number": 1, "weight_kg": "10", "reps": 8, "is_bodyweight": True, "done": True},
        {"key": "b", "exercise": b, "set_number": 2, "reps": 12, "is_bodyweight": True, "done": True},
        {"key": "c", "exercise": t, "set_number": 1, "seconds": 45, "done": True},
        {"key": "d", "exercise": t, "set_number": 2, "seconds": 60, "done": True},
    ])
    d = client_user.get(f"{W}exercise-details/", {"exercise": b}).json()
    r = d["records"]
    assert d["kind"] == "bodyweight"
    assert r["max_added"]["value"] == 10 and r["max_reps"]["value"] >= 12
    assert r["max_added_volume"]["value"] >= 80 and d["total_added"] >= 80
    assert d["series"][-1]["added_volume"] == 80 and d["series"][-1]["total_reps"] == 20
    d = client_user.get(f"{W}exercise-details/", {"exercise": t}).json()
    assert d["kind"] == "duration" and d["records"]["max_duration"]["value"] >= 60
    assert d["series"][-1]["duration"] == 105 and d["total_seconds"] >= 105
