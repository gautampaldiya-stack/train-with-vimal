"""M73 (Probid 1 Dec): every change a client makes to a meal log is kept for the coach: who, what, old → new, when.
Client profile → Logs → Meals shows the day's changes and an Edited flag; the Activity feed has a row per change."""
from apps.activity.models import ActivityEvent
from apps.accounts.models import User

from .test_food_phase3 import _act, _meal, _today


def _riya():
    return User.objects.get(email="riya@example.com")


def test_portion_change_undo_and_delete_are_kept_old_to_new(client_user, admin):
    meal = _meal(client_user)
    a = meal["items"][0]
    day, _ = _act(client_user, meal, "eat")
    _act(client_user, meal, "portions", portions={str(a["item"]): a["planned_quantity"] * 2})
    _act(client_user, meal, "unlog")
    row = next(x for x in _act(client_user, meal, "eat")[0]["log"] if x["meal"] == meal["id"])
    assert client_user.delete(f"/api/v1/me/food-log/{row['id']}/").status_code == 200

    rid = _riya().id
    d = admin.get(f"/api/v1/clients/{rid}/food/", {"date": _today()}).json()
    edits = d["edits"]
    portion = next(e for e in edits if e["verb"].startswith("changed a portion"))
    assert portion["what"] == a["name"] and portion["meal"] == meal["name"]
    assert float(portion["to"].split()[0]) == 2 * float(portion["from"].split()[0]) and portion["to"].endswith(" g")
    gone = next(e for e in edits if e["verb"] == "removed a food")
    assert gone["what"] == row["name"] and gone["to"] == "Removed" and "kcal" in gone["from"]
    undo = next(e for e in edits if e["verb"].startswith("undid"))
    assert (undo["from"], undo["to"]) == ("Logged", "Not logged")
    assert all(e["by"] and e["at"] for e in edits)

    # the Meals table flags the day, and each change is an Activity row with old → new
    rows = admin.get(f"/api/v1/clients/{rid}/food/", {"range": "7d"}).json()["results"]
    assert next(r for r in rows if str(r["date"]) == _today())["edited"] is True
    ev = ActivityEvent.objects.filter(client_id=rid, kind="meal", meta__edit=True)
    assert ev.count() == len(edits) and all(e.change_from and e.change_to for e in ev)


def test_off_plan_portion_change_is_kept(client_user, admin):
    r = client_user.post("/api/v1/me/food-log/", {"meal_name": "Other", "name": "Samosa", "kcal": 260, "protein": 4,
                                                   "carbs": 30, "fat": 14, "other_time": True, "date": _today()},
                         format="json")
    assert r.status_code == 201, r.content
    e = r.json()
    r = client_user.patch(f"/api/v1/me/food-log/{e['id']}/", {"quantity": 2}, format="json")
    assert r.status_code == 200, r.content
    edits = admin.get(f"/api/v1/clients/{_riya().id}/food/", {"date": _today()}).json()["edits"]
    assert [(x["what"], x["from"], x["to"]) for x in edits] == [("Samosa", "1 serving", "2 serving")]


def test_workout_table_flags_an_edited_workout(client_user, admin):
    from .test_workout_edit_h import W, _finished, _rdl
    from apps.training.models import WorkoutLog
    from datetime import timedelta

    e = _rdl()
    w = _finished(client_user, [{"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8,
                                 "done": True}])
    wl = WorkoutLog.objects.get(id=w["id"])
    rows = admin.get(f"/api/v1/clients/{wl.client_id}/workouts/", {"range": "7d"}).json()["results"]
    assert next(r for r in rows if r["id"] == w["id"])["edited"] == 0
    start = wl.finished_at - timedelta(seconds=wl.duration_seconds)
    client_user.put(f"{W}{w['id']}/edit/", {"started_at": start.isoformat(), "finished_at": wl.finished_at.isoformat(),
                                           "sets": [{"id": w["sets"][0]["id"], "exercise": e, "set_number": 1,
                                                     "weight_kg": "62.5", "reps": 8}]}, format="json")
    rows = admin.get(f"/api/v1/clients/{wl.client_id}/workouts/", {"range": "7d"}).json()["results"]
    assert next(r for r in rows if r["id"] == w["id"])["edited"] == 1
    d = admin.get(f"/api/v1/clients/{wl.client_id}/workouts/{wl.id}/").json()
    assert d["edits"][0]["changes"] == ["Romanian Deadlift set 1: 60 kg × 8 → 62.5 kg × 8"]
    assert d["edits"][0]["by"]


def test_exercise_list_matches_the_records_tab(client_user, admin):
    """M74: Logs → Exercises lists what the client did, with the same records as the exercise's Records tab."""
    from .test_workout_edit_h import _finished, _rdl
    from apps.training.models import WorkoutLog

    e = _rdl()
    w = _finished(client_user, [
        {"key": "a", "exercise": e, "set_number": 1, "weight_kg": "60", "reps": 8, "done": True},
        {"key": "b", "exercise": e, "set_number": 2, "weight_kg": "70", "reps": 5, "done": True},
    ])
    cid = WorkoutLog.objects.get(id=w["id"]).client_id
    r = admin.get(f"/api/v1/clients/{cid}/workouts/exercises/", {"range": "7d"})
    assert r.status_code == 200, r.content
    row = next(x for x in r.json()["results"] if x["id"] == str(e))
    assert row["name"] == "Romanian Deadlift" and row["times"] >= 1 and row["times_all"] >= row["times"]
    assert row["heaviest"]["weight_kg"] == 70 and row["heaviest"]["reps"] == 5
    rec = admin.get(f"/api/v1/clients/{cid}/workouts/exercise-details/", {"exercise": str(e)}).json()["records"]
    assert row["heaviest"] == rec["heaviest"] and row["best_e1rm"] == rec["best_e1rm"]
    assert row["best_volume"] == rec["best_volume"]
