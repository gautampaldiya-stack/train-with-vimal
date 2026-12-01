"""Tracker Q5 (Probid 1 Dec): an exercise in a plan can carry up to 4 alternatives (like the food swap in meals).
They save with the plan tree, come back with names, and the client's logger gets them in full for one-tap
"Do X instead" under Skip."""
from django.utils import timezone

from apps.accounts.models import User
from apps.clients.metrics import active_program, program_day_for
from apps.training.models import AssignmentStatus, Exercise, ProgramAssignment


def _tree(prog, alts=None):
    return [{
        "id": w.id, "number": w.number,
        "days": [{
            "id": d.id, "weekday": d.weekday, "name": d.name, "is_rest": d.is_rest, "rest_note": d.rest_note,
            "exercises": [{"id": e.id, "exercise": str(e.exercise_id), "order": e.order, "sets": e.sets, "reps": e.reps,
                           **({"alternatives": alts(e)} if alts else {})}
                          for e in d.exercises.all()],
        } for d in w.days.all()],
    } for w in prog.program_weeks.all()]


def _setup(trainer):
    riya = User.objects.get(email="riya@example.com")
    a = ProgramAssignment.objects.filter(client=riya, status=AssignmentStatus.ACTIVE).first()
    url = f"/api/v1/clients/{riya.id}/programs/{a.id}/custom-structure/"
    assert trainer.post(url.replace("custom-structure", "customise")).status_code == 200
    a.refresh_from_db()
    return riya, a, url


def _first_row(prog):
    for w in prog.program_weeks.all():
        for d in w.days.all():
            for e in d.exercises.all():
                return e
    return None


def test_alternatives_save_and_come_back_with_names(trainer):
    riya, a, url = _setup(trainer)
    prog = a.custom_program or a.program
    row = _first_row(prog)
    others = list(Exercise.objects.exclude(id=row.exercise_id)[:2])
    weeks = _tree(prog, lambda e: [str(o.id) for o in others] if e.id == row.id else [])
    r = trainer.put(url, {"weeks": weeks}, format="json")
    assert r.status_code == 200, r.content
    saved = [e for w in r.json()["program_weeks"] for d in w["days"] for e in d["exercises"] if e["id"] == row.id][0]
    assert saved["alternatives"] == [str(o.id) for o in others]
    assert [x["name"] for x in saved["alternatives_detail"]] == [o.name for o in others]


def test_alternatives_rules(trainer):
    riya, a, url = _setup(trainer)
    prog = a.custom_program or a.program
    row = _first_row(prog)
    five = [str(x.id) for x in Exercise.objects.exclude(id=row.exercise_id)[:5]]
    for bad in (five, [str(row.exercise_id)], ["00000000-0000-0000-0000-000000000000"]):
        weeks = _tree(prog, lambda e, bad=bad: bad if e.id == row.id else [])
        r = trainer.put(url, {"weeks": weeks}, format="json")
        assert r.status_code == 400, (bad, r.content)
    row.refresh_from_db()
    assert row.alternatives == []


def test_logger_gets_alternatives_in_full(client_user):
    riya = User.objects.get(email="riya@example.com")
    today = timezone.localdate()
    pa = active_program(riya, today)
    pd = program_day_for(pa, today)
    if pd is None or not pd.exercises.exists():
        import pytest
        pytest.skip("no exercises today")
    e = pd.exercises.first()
    alt = Exercise.objects.exclude(id=e.exercise_id).first()
    e.alternatives = [str(alt.id)]
    e.save(update_fields=["alternatives"])
    body = client_user.get("/api/v1/me/train/").json()
    row = next(x for x in body["exercises"] if x["id"] == e.id)
    assert row["alternatives_full"][0]["id"] == str(alt.id)
    assert row["alternatives_full"][0]["name"] == alt.name
