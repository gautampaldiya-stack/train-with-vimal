"""Probid 2 Dec: the client can reorder the exercises in the logger; the order is saved with the workout and comes
back (another phone, history, the coach's log)."""
from apps.accounts.models import User
from apps.clients.metrics import active_program
from apps.training.models import ProgramDay, WorkoutLog


def test_logger_order_is_saved_and_returned(client_user):
    riya = User.objects.get(email="riya@example.com")
    pa = active_program(riya)
    pd = next((d for d in ProgramDay.objects.filter(week__program=pa.effective_program)
               if d.exercises.count() >= 2), None)
    WorkoutLog.objects.filter(client=riya, status="in_progress").delete()
    r = client_user.post("/api/v1/me/workouts/", {"program_day": pd.id}, format="json")
    assert r.status_code in (200, 201), r.content
    wid = r.json()["id"]
    ids = [str(e.exercise_id) for e in pd.exercises.order_by("order")]
    order = list(reversed(ids))
    r = client_user.put(f"/api/v1/me/workouts/{wid}/state/", {"sets": [], "order": order + [order[0]]}, format="json")
    assert r.status_code == 200, r.content
    assert r.json()["order"] == list(dict.fromkeys(order))  # no repeats
    assert client_user.get(f"/api/v1/me/workouts/{wid}/").json()["order"] == list(dict.fromkeys(order))
    # a state without "order" keeps it
    client_user.put(f"/api/v1/me/workouts/{wid}/state/", {"sets": []}, format="json")
    assert WorkoutLog.objects.get(id=wid).order == list(dict.fromkeys(order))
    r = client_user.put(f"/api/v1/me/workouts/{wid}/state/", {"sets": [], "order": ["nope"]}, format="json")
    assert r.status_code == 400
