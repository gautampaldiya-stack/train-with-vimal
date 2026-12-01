"""Tracker N (Probid 1 Dec, D-97): a package is built for one client in the client profile (no library page): name,
price, weeks, service type and the workout / meal / supplement plans and habits it bundles. Assigning starts all of
them on its start date; one runs at a time, the next waits as a Draft and can be Scheduled in the last 15 days;
alerts at 15 / 10 / 5 days; At risk from 10 days."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.habits.models import Habit, HabitAssignment
from apps.packages import services
from apps.packages.models import ClientPackage
from apps.training.models import AssignmentStatus, Program, ProgramAssignment


@pytest.fixture
def body(db):
    prog = Program.objects.filter(is_master=True, archived_at__isnull=True).first()
    return {"name": "3 months · Gym", "weeks": prog.weeks + 4, "price": "9000", "service_type": "Weight loss",
            "program": str(prog.id), "habits": [str(h.id) for h in Habit.objects.all()[:2]]}


@pytest.fixture
def isha(db):
    u = User.objects.get(full_name="Isha Rao")
    ClientPackage.objects.filter(client=u).delete()
    return u


def _url(c, *rest):
    return "/".join([f"/api/v1/clients/{c.id}/packages", *rest, ""])


def test_build_and_assign_today_starts_everything(admin, isha, body, django_capture_on_commit_callbacks):
    with django_capture_on_commit_callbacks(execute=True):
        r = admin.post(_url(isha), {**body, "amount_paid": "9000", "paid_on": str(timezone.localdate())},
                       format="json")
    assert r.status_code == 201, r.content
    cur = r.json()["current"][0]
    assert cur["status"] == "active" and cur["week"] == 1 and float(cur["amount_paid"]) == 9000
    cpk = ClientPackage.objects.get(id=cur["id"])
    pa = cpk.program_assignment
    assert pa.status == AssignmentStatus.ACTIVE and pa.end_date == cpk.end_date
    # a longer package than the plan: the client's copy gets the extra weeks, empty
    assert pa.custom_program.weeks == body["weeks"] == pa.custom_program.program_weeks.count()
    assert set(str(x) for x in HabitAssignment.objects.filter(client=isha, active=True)
               .values_list("habit_id", flat=True)) == set(body["habits"])
    assert cur["plans"]["workout"]["weeks"] == body["weeks"]
    isha.client_profile.refresh_from_db()
    assert isha.client_profile.package_name == body["name"]


def test_validation(admin, isha, body):
    assert admin.post(_url(isha), {**body, "name": "x"}, format="json").status_code == 400
    assert admin.post(_url(isha), {**body, "weeks": 0}, format="json").status_code == 400
    assert admin.post(_url(isha), {**body, "price": "-5"}, format="json").status_code == 400
    r = admin.post(_url(isha), {"name": "Empty", "weeks": 4}, format="json")
    assert r.status_code == 400 and "at least one plan" in r.json()["error"]["message"]
    future = str(timezone.localdate() + timedelta(days=2))
    assert admin.post(_url(isha), {**body, "paid_on": future}, format="json").status_code == 400
    past = str(timezone.localdate() - timedelta(days=1))
    assert admin.post(_url(isha), {**body, "start_date": past}, format="json").status_code == 400


def test_one_package_at_a_time_then_draft_then_schedule(admin, isha, body):
    admin.post(_url(isha), body, format="json")
    r = admin.post(_url(isha), body, format="json")
    assert r.status_code == 400 and "Draft" in r.json()["error"]["message"]
    r = admin.post(_url(isha), {**body, "draft": True, "name": "Next 3 months"}, format="json")
    assert r.status_code == 201
    draft = r.json()["drafts"][0]
    assert draft["status"] == "draft" and draft["can_schedule"] is False
    # a draft changes as a whole
    r = admin.patch(_url(isha, draft["id"]), {"weeks": 4, "name": "Next month"}, format="json")
    assert r.status_code == 200 and r.json()["drafts"][0]["weeks"] == 4
    assert admin.post(_url(isha, draft["id"], "schedule")).status_code == 400
    cur = ClientPackage.objects.get(client=isha, state="on")
    today = timezone.localdate()
    cur.start_date, cur.end_date = today - timedelta(days=60), today + timedelta(days=9)
    cur.save()
    r = admin.post(_url(isha, draft["id"], "schedule"))
    assert r.status_code == 200, r.content
    nxt = r.json()["up_next"][0]
    assert nxt["status"] == "scheduled" and nxt["start_date"] == str(cur.end_date + timedelta(days=1))
    # a scheduled one: only its record changes
    admin.patch(_url(isha, nxt["id"]), {"weeks": 26, "amount_paid": "4000"}, format="json")
    cpk = ClientPackage.objects.get(id=nxt["id"])
    assert cpk.weeks == 4 and float(cpk.amount_paid) == 4000
    pa_id = cpk.program_assignment_id
    assert admin.delete(_url(isha, nxt["id"])).status_code == 200
    assert not ProgramAssignment.objects.filter(id=pa_id).exists()


def test_future_start_is_scheduled_and_rolls(admin, isha, body):
    today = timezone.localdate()
    r = admin.post(_url(isha), {**body, "start_date": str(today + timedelta(days=3))}, format="json")
    up = r.json()["up_next"][0]
    assert up["status"] == "scheduled" and up["week"] is None
    cpk = ClientPackage.objects.get(id=up["id"])
    services.roll(today + timedelta(days=3))
    cpk.refresh_from_db()
    assert cpk.started is True


def test_alerts_and_at_risk(admin, isha, body, monkeypatch):
    admin.post(_url(isha), body, format="json")
    cpk = ClientPackage.objects.get(client=isha, state="on")
    today = timezone.localdate()
    cpk.end_date = today + timedelta(days=9)  # 10 days left
    cpk.save()
    sent = []
    monkeypatch.setattr("apps.notifications.staff.team_alert", lambda *a, **k: sent.append(a[2]))
    services.roll(today)
    services.roll(today)  # once per step
    mine = [x for x in sent if x.startswith("Isha")]
    assert len(mine) == 1 and "10 days" in mine[0]
    cpk.refresh_from_db()
    assert cpk.alerts_sent == [10, 15]
    page = admin.get(_url(isha)).json()
    assert page["at_risk"] == "Package ends in 10 days" and page["current"][0]["status"] == "ending_soon"


def test_end_now(admin, isha, body):
    admin.post(_url(isha), body, format="json")
    cpk = ClientPackage.objects.get(client=isha, state="on")
    r = admin.post(_url(isha, str(cpk.id), "end"))
    assert r.status_code == 200 and r.json()["history"][0]["status"] == "completed"
    cpk.refresh_from_db()
    assert cpk.program_assignment.status == AssignmentStatus.ENDED
    assert not HabitAssignment.objects.filter(client=isha, active=True, habit_id__in=body["habits"]).exists()
    assert admin.post(_url(isha, str(cpk.id), "nope")).status_code == 404


def test_trainer_only_their_clients(trainer, db):
    other = User.objects.filter(role="client").exclude(client_profile__trainer__email="aman@trainwithvimal.com") \
        .first()
    if other:
        assert trainer.get(_url(other)).status_code == 404


def test_options_and_client_view(admin, client_user, db):
    o = admin.get("/api/v1/packages/options/").json()
    assert o["weeks"] == [4, 12, 26] and o["programs"]
    assert client_user.get("/api/v1/packages/options/").status_code == 403
    riya = User.objects.get(email="riya@example.com")
    body = client_user.get("/api/v1/me/package/").json()
    cur = ClientPackage.objects.filter(client=riya, state="on").first()
    assert (body["current"] or {}).get("name") == (cur.name if cur else None)
    if cur:
        assert "amount_paid" not in body["current"] and body["current"]["plans"]


def test_client_sees_the_package_on_account_and_home(admin, client_user, db):
    """Client app: the Profile / More page shows the package (no money); Home says when a waiting one starts."""
    riya = User.objects.get(email="riya@example.com")
    ClientPackage.objects.filter(client=riya).delete()
    prog = Program.objects.filter(is_master=True, archived_at__isnull=True).first()
    start = timezone.localdate() + timedelta(days=3)
    r = admin.post(_url(riya), {"name": "Next 12 weeks", "weeks": 12, "price": "12000", "program": str(prog.id),
                                "start_date": str(start)}, format="json")
    assert r.status_code == 201, r.content
    acc = client_user.get("/api/v1/me/account/").json()["package"]
    assert acc["current"] is None and acc["next"]["name"] == "Next 12 weeks"
    assert acc["next"]["start_date"] == str(start) and "price" not in acc["next"]
    home = client_user.get("/api/v1/me/home/").json()
    assert home["package_starts"] == {"name": "Next 12 weeks", "start_date": str(start), "weeks": 12}
