"""M75 (Probid 1 Dec): the plan can give one set its own rest and an extra timer (e.g. 1:00 "Walk" after the rest),
in the library plan and in a client's own plan; the client's Train data carries it and Logs compare against it."""
from apps.accounts.models import User
from apps.training.models import AssignmentStatus, Program, ProgramAssignment, ProgramExercise, SetLog, WorkoutLog
from apps.training.serializers import ProgramExerciseSerializer


def _tree(prog, rests=None):
    out = []
    for w in prog.program_weeks.all():
        days = []
        for d in w.days.all():
            exs = []
            for e in d.exercises.all():
                row = {"id": e.id, "exercise": str(e.exercise_id), "order": e.order, "sets": e.sets, "reps": e.reps}
                if rests is not None:
                    row["set_rests"] = rests
                exs.append(row)
            days.append({"id": d.id, "weekday": d.weekday, "name": d.name, "is_rest": d.is_rest,
                         "rest_note": d.rest_note, "exercises": exs})
        out.append({"id": w.id, "number": w.number, "days": days})
    return out


def _check(data):
    s = ProgramExerciseSerializer(data=data, partial=True)
    return s.is_valid(), s


def test_set_rests_are_validated_and_cleaned(db):
    ok, s = _check({"sets": 3, "set_rests": [
        {"set": 2, "rest": 120, "extra": 60, "extra_label": " Walk "},
        {"set": 1, "rest": 45},
        {"set": 3, "rest": None, "extra": None},  # nothing of its own: dropped
    ]})
    assert ok, s.errors
    assert s.validated_data["set_rests"] == [
        {"set": 1, "rest": 45, "extra": None, "extra_label": ""},
        {"set": 2, "rest": 120, "extra": 60, "extra_label": "Walk"},
    ]
    # a set the plan does not have any more is dropped
    ok, s = _check({"sets": 2, "set_rests": [{"set": 3, "rest": 30}]})
    assert ok and s.validated_data["set_rests"] == []
    for bad in ([{"set": 0, "rest": 30}], [{"set": 1, "rest": 301}], [{"set": 1, "extra": 0}],
                [{"set": 1, "rest": 30}, {"set": 1, "rest": 40}], [{"set": 1, "rest": "60"}],
                [{"set": 1, "extra": 30, "extra_label": "x" * 25}], [{"set": 1, "rest": 30, "evil": 1}], "nope"):
        ok, s = _check({"set_rests": bad})
        assert not ok and "set_rests" in s.errors, bad


def test_library_plan_saves_set_rests_and_copies_keep_them(admin):
    prog = Program.objects.filter(program_weeks__days__exercises__isnull=False).distinct().first()
    rests = [{"set": 1, "rest": 30, "extra": 45, "extra_label": "Stretch"}]
    r = admin.put(f"/api/v1/programs/{prog.id}/structure/", {"weeks": _tree(prog, rests)}, format="json")
    assert r.status_code == 200, r.content
    pe = ProgramExercise.objects.filter(day__week__program=prog).first()
    assert pe.set_rests == [{"set": 1, "rest": 30, "extra": 45, "extra_label": "Stretch"}]
    from apps.training import services

    copy = services.duplicate_program(prog, actor=None)  # "Duplicate" and client copies use the same field list
    assert ProgramExercise.objects.filter(day__week__program=copy).first().set_rests == pe.set_rests


def test_client_plan_edit_saves_set_rests_and_train_shows_them(trainer, client_user):
    riya = User.objects.get(email="riya@example.com")
    a = ProgramAssignment.objects.filter(client=riya, status=AssignmentStatus.ACTIVE).first()
    url = f"/api/v1/clients/{riya.id}/programs/{a.id}/custom-structure/"
    assert trainer.post(url.replace("custom-structure", "customise")).status_code == 200
    a.refresh_from_db()
    rests = [{"set": 2, "rest": 150, "extra": 60, "extra_label": "Walk"}]
    r = trainer.put(url, {"weeks": _tree(a.custom_program or a.program, rests)}, format="json")
    assert r.status_code == 200, r.content
    ex = r.json()["program_weeks"][0]["days"]
    got = [e["set_rests"] for d in ex for e in d["exercises"]]
    assert got and all(g == [{"set": 2, "rest": 150, "extra": 60, "extra_label": "Walk"}] for g in got)
    # a bad row answers in the one error shape
    bad = _tree(a.custom_program or a.program, [{"set": 1, "rest": 999}])
    r = trainer.put(url, {"weeks": bad}, format="json")
    assert r.status_code == 400 and "error" in r.json()
    # the client's Train data carries the plan's own set rests
    d = client_user.get("/api/v1/me/train/").json()
    for e in d.get("exercises") or []:
        assert "set_rests" in e


def test_logs_compare_against_the_sets_own_rest(client_user):
    pe = ProgramExercise.objects.select_related("day").first()
    pe.rest_seconds = 90
    pe.set_rests = [{"set": 2, "rest": 120, "extra": 30, "extra_label": "Walk"}]
    pe.save(update_fields=["rest_seconds", "set_rests"])
    WorkoutLog.objects.filter(client__email="riya@example.com", status="in_progress").delete()
    wid = client_user.post("/api/v1/me/workouts/", {"name": "M75"}, format="json").json()["id"]
    WorkoutLog.objects.filter(id=wid).update(program_day=pe.day)
    e = str(pe.exercise_id)
    rows = [{"key": f"s{n}", "exercise": e, "program_exercise": pe.id, "set_number": n, "weight_kg": "20", "reps": 8,
             "done": True, "rest_planned": 150 if n == 2 else 90} for n in (1, 2)]
    r = client_user.put(f"/api/v1/me/workouts/{wid}/state/", {"sets": rows}, format="json")
    assert r.status_code == 200, r.content
    by = {s["client_key"]: s for s in r.json()["sets"]}
    assert by["s1"]["rest_coach"] == 90
    assert by["s2"]["rest_coach"] == 150  # 2:00 of its own + the 0:30 extra timer
    assert SetLog.objects.filter(workout_id=wid).count() == 2
