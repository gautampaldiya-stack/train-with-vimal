"""M77 (Probid 30 Nov): tap an Activity row → detail sheet. Workout (exercises, sets, BPM), meal (foods, time),
check-in (answers), a change (old → new, who). Coach edits of a client log each field with the editor's name."""
import pytest
from django.contrib.auth import get_user_model

from apps.activity.models import ActivityEvent

pytestmark = pytest.mark.django_db


def _riya():
    return get_user_model().objects.get(email="riya@example.com")


def test_workout_row_opens_the_sets(admin):
    from apps.training.models import WorkoutLog

    riya = _riya()
    wl = WorkoutLog.objects.filter(client=riya, sets__done=True).distinct().first()
    e = ActivityEvent.objects.create(actor=riya, actor_label=riya.full_name, kind="workout", verb="finished a workout",
                                     target_type="WorkoutLog", target_id=str(wl.pk), target_label=wl.name, client=riya)
    d = admin.get(f"/api/v1/activity/{e.id}/").json()
    assert d["tab"] == "logs" and d["log"] == "workouts" and d["client"]["id"] == str(riya.id)
    assert d["sections"] and d["sections"][0]["rows"][0]["label"].startswith("Set")
    assert any(s["label"] == "Sets" for s in d["stats"])


def test_meal_log_writes_one_row_and_opens_the_foods(admin, django_capture_on_commit_callbacks):
    from apps.nutrition import services

    riya = _riya()
    with django_capture_on_commit_callbacks(execute=True):
        services.log_food(riya, meal_name="Late snack", name="Banana", kcal=100, protein=1, carbs=25, fat=0,
                          other_time=True)
        services.log_food(riya, meal_name="Late snack", name="Milk", kcal=120, protein=6, carbs=10, fat=6,
                          other_time=True)
    rows = ActivityEvent.objects.filter(client=riya, kind="meal", meta__meal="Late snack")
    assert rows.count() == 1
    d = admin.get(f"/api/v1/activity/{rows.first().id}/").json()
    assert d["log"] == "meals" and [r["label"] for r in d["sections"][0]["rows"]] == ["Banana", "Milk"]
    assert any(s["label"] == "Calories" and s["value"] == "220 kcal" for s in d["stats"])


def test_checkin_row_opens_the_answers(admin):
    from apps.checkins.models import Submission

    sub = Submission.objects.filter(answers__isnull=False).distinct().first()
    e = ActivityEvent.objects.create(actor=sub.client, actor_label=sub.client.full_name, kind="checkin",
                                     verb=f"sent {sub.form.name}", target_type="Submission", target_id=str(sub.pk),
                                     client=sub.client)
    d = admin.get(f"/api/v1/activity/{e.id}/").json()
    assert d["log"] in ("daily", "weekly") and d["sections"][0]["rows"]


def test_coach_edit_logs_each_change_with_the_editor(admin, django_capture_on_commit_callbacks):
    riya = _riya()
    with django_capture_on_commit_callbacks(execute=True):
        r = admin.patch(f"/api/v1/clients/{riya.id}/", {"city": "Pune Test", "weekly_checkin": False}, format="json")
    assert r.status_code == 200
    city = ActivityEvent.objects.filter(client=riya, verb="changed city").latest("created_at")
    assert city.change_to == "Pune Test" and city.actor.is_admin
    wk = ActivityEvent.objects.filter(client=riya, verb="changed Weekly check-in").latest("created_at")
    assert (wk.change_from, wk.change_to) == ("On", "Off")
    d = admin.get(f"/api/v1/activity/{wk.id}/").json()
    assert d["change"] == {"from": "On", "to": "Off"} and d["tab"] == "overview"
    # one sentence says who / when / where (D-120: no "When / By / From" tiles)
    assert d["summary"].startswith(wk.actor_label) and " on " in d["summary"] and not d["stats"]


def test_trainer_opens_rows_of_own_clients_only(trainer, django_capture_on_commit_callbacks):
    other = get_user_model().objects.filter(client_profile__isnull=False).exclude(
        client_profile__trainer__email="aman@trainwithvimal.com").first()
    e = ActivityEvent.objects.create(actor_label="X", kind="client", verb="did a thing", client=other)
    assert trainer.get(f"/api/v1/activity/{e.id}/").status_code == 404
