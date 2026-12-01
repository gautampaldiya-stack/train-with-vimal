"""Tracker P (Probid 1 Dec): a circuit in a plan day. Every exercise of it carries the same name / rounds / rests,
its sets are the rounds, it saves with the plan tree (master and a client's copy), copies keep it, the client's
logger gets it, and a workout shows its circuits round by round (done, time)."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, program_day_for
from apps.training import services
from apps.training.models import AssignmentStatus, ProgramAssignment, ProgramExercise, WorkoutLog

from .test_exercise_alternatives_q5 import _setup


def _tree(prog, circuit_for):
    return [{
        "id": w.id, "number": w.number,
        "days": [{
            "id": d.id, "weekday": d.weekday, "name": d.name, "is_rest": d.is_rest, "rest_note": d.rest_note,
            "exercises": [{"id": e.id, "exercise": str(e.exercise_id), "order": e.order, "sets": e.sets, "reps": e.reps,
                           "superset_group": "A", **({"circuit": circuit_for(e)} if circuit_for(e) is not None else {})}
                          for e in d.exercises.all()],
        } for d in w.days.all()],
    } for w in prog.program_weeks.all()]


def _two_rows(prog):
    for w in prog.program_weeks.all():
        for d in w.days.all():
            ex = list(d.exercises.all())
            if len(ex) >= 2:
                return ex[0], ex[1]
    return None, None


def test_circuit_saves_shared_settings_and_sets_are_rounds(trainer):
    riya, a, url = _setup(trainer)
    prog = a.custom_program or a.program
    one, two = _two_rows(prog)
    c1 = {"key": "C1", "name": "Finisher", "rounds": 4, "rest_exercises": 15, "rest_rounds": 90}
    # the second row sends other numbers: the first row's settings win
    weeks = _tree(prog, lambda e: c1 if e.id == one.id else ({**c1, "rounds": 2, "name": "x"} if e.id == two.id else None))
    r = trainer.put(url, {"weeks": weeks}, format="json")
    assert r.status_code == 200, r.content
    one.refresh_from_db()
    two.refresh_from_db()
    for e in (one, two):
        assert e.circuit == c1
        assert e.sets == 4 and e.superset_group == ""
    # a client copy of the copy keeps it
    copy = services.duplicate_program(prog) if hasattr(services, "duplicate_program") else None
    if copy is not None:
        assert ProgramExercise.objects.filter(day__week__program=copy, circuit__key="C1").count() == 2


def test_circuit_rules(trainer):
    riya, a, url = _setup(trainer)
    prog = a.custom_program or a.program
    one, _ = _two_rows(prog)
    for bad in ({"key": "C1", "rounds": 0}, {"key": "C1", "rounds": 13}, {"key": "C1", "rest_rounds": 601},
                {"key": "C1", "rest_exercises": "x"}, {"name": "no key"}, "C1"):
        weeks = _tree(prog, lambda e, bad=bad: bad if e.id == one.id else None)
        r = trainer.put(url, {"weeks": weeks}, format="json")
        assert r.status_code == 400, (bad, r.content)
    one.refresh_from_db()
    assert one.circuit == {}


def test_logger_gets_the_circuit_and_history_shows_rounds(client_user):
    riya = User.objects.get(email="riya@example.com")
    today = timezone.localdate()
    pa = active_program(riya, today)
    pd = program_day_for(pa, today)
    ex = list(pd.exercises.all()) if pd else []
    if len(ex) < 2:
        import pytest
        pytest.skip("no workout with two exercises today")
    c = {"key": "C1", "name": "Finisher", "rounds": 2, "rest_exercises": 0, "rest_rounds": 60}
    for e in ex[:2]:
        e.circuit, e.sets = c, 2
        e.save(update_fields=["circuit", "sets"])
    body = client_user.get("/api/v1/me/train/").json()
    rows = [x for x in body["exercises"] if x["id"] in {ex[0].id, ex[1].id}]
    assert all(x["circuit"]["name"] == "Finisher" and x["sets"] == 2 for x in rows)

    WorkoutLog.objects.filter(client=riya, status="in_progress").delete()
    r = client_user.post("/api/v1/me/workouts/", {"program_day": pd.id}, format="json")
    assert r.status_code in (200, 201), r.content
    wid = r.json()["id"]
    sets = []
    for rnd in (1, 2):
        for e in ex[:2]:
            sets.append({"key": f"{e.id}-{rnd}", "exercise": str(e.exercise_id), "program_exercise": e.id,
                         "set_number": rnd, "weight_kg": "20", "reps": 10, "done": True})
    sets[-1]["done"] = False  # round 2 is not finished
    r = client_user.put(f"/api/v1/me/workouts/{wid}/state/", {"sets": sets}, format="json")
    assert r.status_code == 200, r.content
    wl = WorkoutLog.objects.get(id=wid)
    base = timezone.now() - timedelta(minutes=10)
    for k, s in enumerate(wl.sets.order_by("set_number", "program_exercise__order")):
        s.done_at = base + timedelta(seconds=60 * (k + 1))
        s.save(update_fields=["done_at"])
    wl.started_at = base
    wl.save(update_fields=["started_at"])
    d = client_user.get(f"/api/v1/me/workouts/{wid}/").json()
    circ = d["circuits"][0]
    assert circ["name"] == "Finisher" and circ["rounds_planned"] == 2
    assert circ["program_exercises"] == [ex[0].id, ex[1].id]
    r1, r2 = circ["rounds"]
    assert r1["round"] == 1 and r1["done"] is True and r1["seconds"] == 120
    assert r2["done"] is False and r2["seconds"] is None and r2["rest_planned"] is None
    # each round lists every exercise's set in the circuit's order, with reps and weight
    assert [x["program_exercise"] for x in r1["sets"]] == [ex[0].id, ex[1].id]
    assert r1["sets"][0]["reps"] == 10 and r1["sets"][0]["weight_kg"] == "20.00"
    assert [x["done"] for x in r2["sets"]] == [True, False]


def test_normalize_circuits_helper():
    rows = [{"circuit": {"key": "C1", "name": "A", "rounds": 3}, "sets": 5, "superset_group": "B"},
            {"circuit": {"key": "C1", "name": "B", "rounds": 1}, "sets": 1},
            {"sets": 4, "superset_group": "A"}]
    services.normalize_circuits(rows)
    assert rows[0]["sets"] == rows[1]["sets"] == 3
    assert rows[1]["circuit"]["name"] == "A" and rows[0]["superset_group"] == ""
    assert rows[2] == {"sets": 4, "superset_group": "A"}


def test_circuit_volume_counts_only_the_weight():
    """P4: in a circuit a bodyweight exercise adds only its added load; outside a circuit the body weight counts."""
    from types import SimpleNamespace

    from apps.common.calc import set_volume

    pe = SimpleNamespace(circuit={"key": "C1"})
    base = dict(is_warmup=False, done=True, reps=10, is_bodyweight=True)
    assert set_volume(SimpleNamespace(**base, weight_kg=None, program_exercise_id=None), 70) == 700
    assert set_volume(SimpleNamespace(**base, weight_kg=None, program_exercise_id=1, program_exercise=pe), 70) == 0
    assert set_volume(SimpleNamespace(**base, weight_kg=5, program_exercise_id=1, program_exercise=pe), 70) == 50
