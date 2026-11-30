"""Probid 30 Nov: clients add exercises on top of the plan and skip planned ones (reason, replaced by)."""
from apps.training.models import Exercise, WorkoutLog

W = "/api/v1/me/workouts/"


def test_picker_lists_exercises(client_user):
    r = client_user.get(f"{W}exercises/", {"search": "dead", "page_size": 5})
    assert r.status_code == 200, r.content
    assert r.json()["results"] and all("dead" in x["name"].lower() for x in r.json()["results"])


def test_skip_and_added_are_recorded(client_user, trainer):
    WorkoutLog.objects.filter(client__email="riya@example.com", status="in_progress").delete()
    a, b = Exercise.objects.filter(log_type="weight_reps")[:2]
    wid = client_user.post(W, {"name": "Skip test"}, format="json").json()["id"]
    r = client_user.put(f"{W}{wid}/state/", {
        "sets": [{"key": "x", "exercise": str(b.id), "set_number": 1, "weight_kg": "20", "reps": 10, "done": True}],
        "skipped": [{"exercise": str(a.id), "reason": "Machine busy", "replaced_by": str(b.id)}],
    }, format="json")
    assert r.status_code == 200, r.content
    sk = r.json()["skipped"][0]
    assert sk["name"] == a.name and sk["reason"] == "Machine busy" and sk["replaced_name"] == b.name
    # a state without "skipped" keeps the list
    client_user.put(f"{W}{wid}/state/", {"sets": []}, format="json")
    assert WorkoutLog.objects.get(id=wid).skipped[0]["reason"] == "Machine busy"
    bad = client_user.put(f"{W}{wid}/state/", {"sets": [], "skipped": [{"exercise": "nope"}]}, format="json")
    assert bad.status_code == 400
