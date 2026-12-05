"""Tracker 80 (Probid 5 Dec): a coach / admin change reaches the client's app and the other staff right away."""
import pytest

from apps.accounts.models import User
from apps.notifications import realtime
from apps.training.models import ProgramAssignment, ProgramExercise


@pytest.fixture
def sent(monkeypatch):
    out = []
    monkeypatch.setattr(realtime, "send_to_user", lambda uid, ev, payload: out.append((uid, ev, payload)))
    return out


def _riya():
    return User.objects.get(email="riya@example.com")


def test_admin_profile_change_tells_the_client_and_her_trainer_not_the_admin(admin, sent):
    riya = _riya()
    vimal = User.objects.get(email="vimal@trainwithvimal.com")
    r = admin.patch(f"/api/v1/clients/{riya.id}/", {"weekly_checkin": False}, format="json")
    assert r.status_code == 200, r.content
    to_client = [p for uid, ev, p in sent if uid == riya.id and ev == "plan_updated"]
    assert to_client and "profile" in to_client[0]["kinds"]
    trainer_id = riya.client_profile.trainer_id
    assert (trainer_id, "client_changed") in [(uid, ev) for uid, ev, _ in sent]
    assert all(p["client"] == str(riya.id) for uid, ev, p in sent if ev == "client_changed")
    assert vimal.id not in [uid for uid, _, _ in sent]  # the one who changed it already sees it


def test_a_plan_edit_reaches_every_client_on_that_plan_once(db, sent, django_capture_on_commit_callbacks):
    a = ProgramAssignment.objects.filter(status="active", client__email="riya@example.com").first()
    prog = a.custom_program_id or a.program_id
    rows = list(ProgramExercise.objects.filter(day__week__program_id=prog)[:3])
    assert rows
    with django_capture_on_commit_callbacks(execute=True):
        for x in rows:  # a big edit: many rows, one event per person
            x.sets = (x.sets or 3) + 1
            x.save()
    to_riya = [p for uid, ev, p in sent if uid == a.client_id and ev == "plan_updated"]
    assert len(to_riya) == 1 and to_riya[0]["kinds"] == ["program"]


def test_the_client_saving_her_own_profile_is_not_news(client_user, sent):
    riya = _riya()
    client_user.patch("/api/v1/me/", {"first_name": riya.first_name}, format="json")
    assert not [1 for _, ev, p in sent if ev == "client_changed" and "profile" in p["kinds"]]
