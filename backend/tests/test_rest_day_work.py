"""Probid 1 Dec: a rest day can carry exercises (cardio, mobility). The client sees and logs it like a workout and
it counts like a normal workout (card answer "Normal workout jaisa"): planned in adherence, reminded, missed."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, planned_workout_days, program_day_for
from apps.training.models import Exercise, ProgramExercise


def _rest_today(email="riya@example.com"):
    u = User.objects.get(email=email)
    today = timezone.localdate()
    pa = active_program(u)
    pd = program_day_for(pa, today)
    pd.is_rest, pd.name, pd.rest_note = True, "Rest", "Easy day"
    pd.save()
    pd.exercises.all().delete()
    return u, pa, pd, today


def test_empty_rest_day_stays_a_plain_rest_day(client_user):
    u, pa, pd, today = _rest_today()
    d = client_user.get("/api/v1/me/train/").json()
    assert d["day"]["is_rest"] is True and d["exercises"] == [] and d["day"]["name"] == ""
    assert d["last_performed"] is None
    assert not pd.has_workout
    assert today not in planned_workout_days(pa, today - timedelta(days=7), today + timedelta(days=7))


def test_rest_day_work_shows_and_counts_as_a_workout(client_user):
    u, pa, pd, today = _rest_today()
    bike = Exercise.objects.filter(muscle_group="cardio").first() or Exercise.objects.first()
    ProgramExercise.objects.create(day=pd, exercise=bike, sets=1, reps="20 min", bpm_min=110, bpm_max=130)
    d = client_user.get("/api/v1/me/train/").json()
    assert d["day"]["is_rest"] is True
    assert [e["exercise"] for e in d["exercises"]] == [str(bike.id)]
    assert d["day"]["name"]  # named by its work ("Cardio"), not empty and not "Rest"
    assert d["day"]["name"] != "Rest"
    # Home: shown like a workout, labelled a rest-day workout
    home = client_user.get("/api/v1/me/home/").json()
    row = next(s for s in home["strip"] if s["today"])
    assert row["rest_work"] is True and row["is_rest"] is False and row["exercises"]
    # a planned workout: adherence counts it, a skip is missed
    assert today in planned_workout_days(pa, today - timedelta(days=7), today + timedelta(days=7))
    assert pd.has_workout
    # the client can start it on the day
    r = client_user.post("/api/v1/me/workouts/", {"program_day": pd.id}, format="json")
    assert r.status_code in (200, 201), r.content
    assert any(s["exercise"] == str(bike.id) for s in r.json()["sets"])


def test_builder_keeps_rest_day_exercises(admin):
    from apps.training.models import Program

    prog = Program.objects.filter(program_weeks__days__is_rest=True).distinct().first()
    rest = prog.program_weeks.first().days.filter(is_rest=True).first()
    bike = Exercise.objects.first()
    weeks = [{
        "id": w.id, "number": w.number,
        "days": [{
            "id": d.id, "weekday": d.weekday, "name": d.name, "is_rest": d.is_rest, "rest_note": d.rest_note,
            "exercises": ([{"id": None, "exercise": str(bike.id), "order": 0, "sets": 1, "reps": "20 min"}]
                          if d.id == rest.id else
                          [{"id": e.id, "exercise": str(e.exercise_id), "order": e.order, "sets": e.sets, "reps": e.reps}
                           for e in d.exercises.all()]),
        } for d in w.days.all()],
    } for w in prog.program_weeks.all()]
    r = admin.put(f"/api/v1/programs/{prog.id}/structure/", {"weeks": weeks}, format="json")
    assert r.status_code == 200, r.content
    rest.refresh_from_db()
    assert rest.is_rest and rest.exercises.count() == 1
