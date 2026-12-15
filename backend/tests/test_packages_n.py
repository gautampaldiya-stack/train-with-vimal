"""Tracker N (Probid 1 Dec, D-97): a package is built for one client in the client profile (no library page): name,
price, weeks, service type and the workout / meal / supplement plans and habits it bundles. Assigning starts all of
them on its start date; one runs at a time, the next waits as a Draft and can be Scheduled in the last 15 days;
alerts at 15 / 10 / 5 days; At risk from 10 days."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.clients import metrics
from apps.habits.models import Habit, HabitAssignment
from apps.packages import services
from apps.packages.models import ClientPackage
from apps.training.models import AssignmentStatus, Program, ProgramAssignment


@pytest.fixture
def body(db):
    prog = Program.objects.filter(is_master=True, archived_at__isnull=True).first()
    return {"name": "3 months · In person", "weeks": prog.weeks + 4, "price": "9000", "service_type": "Weight loss",
            "program": str(prog.id), "habits": [str(h.id) for h in Habit.objects.all()[:2]]}


@pytest.fixture
def isha(db):
    u = User.objects.get(full_name="Isha Rao")
    ClientPackage.objects.filter(client=u).delete()
    return u


@pytest.fixture(autouse=True)
def on_a_monday(monkeypatch):
    """Probid 2 Dec: a package starts on a Monday. These tests run as if today were the coming Monday, so a package
    with no start date starts today."""
    real = timezone.localdate
    day = services.next_monday(real())
    monkeypatch.setattr(timezone, "localdate", lambda *a, **k: real(*a, **k) if a or k else day)
    return day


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
    r = admin.post(_url(isha), {**body, "start_date": str(today + timedelta(days=7))}, format="json")
    up = r.json()["up_next"][0]
    assert up["status"] == "scheduled" and up["week"] is None
    cpk = ClientPackage.objects.get(id=up["id"])
    services.roll(today + timedelta(days=7))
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
    start = timezone.localdate() + timedelta(days=7)
    r = admin.post(_url(riya), {"name": "Next 12 weeks", "weeks": 12, "price": "12000", "program": str(prog.id),
                                "start_date": str(start)}, format="json")
    assert r.status_code == 201, r.content
    acc = client_user.get("/api/v1/me/account/").json()["package"]
    assert acc["current"] is None and acc["next"]["name"] == "Next 12 weeks"
    assert acc["next"]["start_date"] == str(start) and "price" not in acc["next"]
    home = client_user.get("/api/v1/me/home/").json()
    assert home["package_starts"] == {"name": "Next 12 weeks", "start_date": str(start), "weeks": 12}


def test_starts_on_a_monday(admin, isha, body, on_a_monday):
    """Probid 2 Dec: no start date = the coming Monday; any other weekday is refused."""
    r = admin.post(_url(isha), {**body, "start_date": str(on_a_monday + timedelta(days=2))}, format="json")
    assert r.status_code == 400 and "Monday" in str(r.json())
    r = admin.post(_url(isha), {**body, "draft": True}, format="json")
    assert r.json()["drafts"][0]["start_date"] == str(on_a_monday)
    assert services.next_monday(on_a_monday + timedelta(days=1)) == on_a_monday + timedelta(days=7)


def test_edit_package_changes_its_plans(admin, isha, body, on_a_monday):
    """Edit package (Probid 2 Dec): a running package's workout changes from today; the old plan ends yesterday
    and the package keeps a record "A → B"; habits change too. A plan can't be emptied out completely."""
    admin.post(_url(isha), body, format="json")
    cpk = ClientPackage.objects.get(client=isha, state="on")
    old_pa = cpk.program_assignment
    cpk.start_date = on_a_monday - timedelta(days=14)  # running for two weeks
    cpk.save(update_fields=["start_date"])
    old_pa.start_date = cpk.start_date
    old_pa.save(update_fields=["start_date"])
    other = Program.objects.filter(is_master=True, archived_at__isnull=True).exclude(id=body["program"]).first()
    habit = [str(h.id) for h in Habit.objects.all()[2:3]]
    r = admin.patch(_url(isha, str(cpk.id)), {"program": str(other.id), "habits": habit}, format="json")
    assert r.status_code == 200, r.content
    cpk.refresh_from_db()
    old_pa.refresh_from_db()
    assert old_pa.status == AssignmentStatus.ENDED and old_pa.end_date == on_a_monday - timedelta(days=1)
    new = cpk.program_assignment
    assert new.program_id == other.id and new.start_date == on_a_monday and new.end_date == cpk.end_date
    assert [c["slot"] for c in cpk.changes] == ["program", "habit_ids"]
    assert cpk.changes[0]["to"] == other.name and cpk.changes[0]["on"] == str(on_a_monday)
    assert set(str(x) for x in HabitAssignment.objects.filter(client=isha, active=True)
               .values_list("habit_id", flat=True)) == set(habit)
    page = admin.get(_url(isha)).json()["current"][0]
    assert page["plans"]["workout"]["name"] == other.name and page["changes"][0]["label"] == "Workout"
    # the planned workouts of the last two weeks still count the old plan's days (header, adherence)
    two = (cpk.start_date, on_a_monday - timedelta(days=1))
    assert metrics.planned_days(isha, *two) == metrics.planned_workout_days(old_pa, *two) != []
    r = admin.patch(_url(isha, str(cpk.id)), {"program": None, "habits": []}, format="json")
    assert r.status_code == 400


def test_scheduled_package_plan_swaps_before_it_starts(admin, isha, body, on_a_monday):
    r = admin.post(_url(isha), {**body, "start_date": str(on_a_monday + timedelta(days=7))}, format="json")
    cpk = ClientPackage.objects.get(id=r.json()["up_next"][0]["id"])
    old = cpk.program_assignment_id
    other = Program.objects.filter(is_master=True, archived_at__isnull=True).exclude(id=body["program"]).first()
    admin.patch(_url(isha, str(cpk.id)), {"program": str(other.id)}, format="json")
    cpk.refresh_from_db()
    assert not ProgramAssignment.objects.filter(id=old).exists()
    assert cpk.program_assignment.start_date == cpk.start_date and cpk.changes == []


def test_history_shows_packages(admin, isha, body, on_a_monday):
    """Client profile → History (Probid 2 Dec): a Package row in Plans over time (which package, from when to when)
    and the package and its plan changes in the Journey."""
    admin.post(_url(isha), body, format="json")
    cpk = ClientPackage.objects.get(client=isha, state="on")
    other = Program.objects.filter(is_master=True, archived_at__isnull=True).exclude(id=body["program"]).first()
    admin.patch(_url(isha, str(cpk.id)), {"program": str(other.id)}, format="json")
    d = admin.get(f"/api/v1/clients/{isha.id}/history/").json()
    row = d["timeline"]["rows"][0]
    assert row["key"] == "package" and row["label"] == "Package"
    bar = row["bars"][0]
    assert bar["label"] == body["name"] and bar["status"] == "cur" and bar["start"] == str(cpk.start_date)
    assert bar["end"] == str(cpk.end_date)
    titles = [i["title"] for m in d["months"] for i in m["items"]]
    assert f"Started {body['name']}" in titles and f"Workout changed in {body['name']}" in titles


def test_plan_change_in_a_running_package_starts_next_monday(admin, isha, body, on_a_monday, monkeypatch):
    """Probid 2 Dec: a plan changed mid-week in a running package starts on the next Monday; until then the client
    keeps the current plan. Picking the current plan again takes the change out."""
    admin.post(_url(isha), body, format="json")
    cpk = ClientPackage.objects.get(client=isha, state="on")
    old_pa = cpk.program_assignment
    real = timezone.localdate
    wed = on_a_monday + timedelta(days=2)
    monkeypatch.setattr(timezone, "localdate", lambda *a, **k: real(*a, **k) if a or k else wed)
    other = Program.objects.filter(is_master=True, archived_at__isnull=True).exclude(id=body["program"]).first()
    r = admin.patch(_url(isha, str(cpk.id)), {"program": str(other.id)}, format="json")
    assert r.status_code == 200, r.content
    cpk.refresh_from_db()
    old_pa.refresh_from_db()
    nxt = on_a_monday + timedelta(days=7)
    assert cpk.program_assignment_id == old_pa.id and old_pa.status == AssignmentStatus.ACTIVE
    assert cpk.pending["on"] == str(nxt) and cpk.changes == []
    p = admin.get(_url(isha)).json()["current"][0]["pending"]
    assert p["items"][0]["label"] == "Workout" and p["items"][0]["to"] == other.name
    # back to the current plan: nothing waits
    admin.patch(_url(isha, str(cpk.id)), {"program": body["program"]}, format="json")
    cpk.refresh_from_db()
    assert cpk.pending == {}
    admin.patch(_url(isha, str(cpk.id)), {"program": str(other.id)}, format="json")
    # next Monday the daily roll makes the change
    monkeypatch.setattr(timezone, "localdate", lambda *a, **k: real(*a, **k) if a or k else nxt)
    services.roll(nxt)
    cpk.refresh_from_db()
    old_pa.refresh_from_db()
    assert cpk.pending == {} and cpk.program_assignment.program_id == other.id
    assert cpk.program_assignment.start_date == nxt and old_pa.end_date == nxt - timedelta(days=1)
    assert cpk.changes[0]["on"] == str(nxt) and cpk.changes[0]["by"]


def test_past_package_record_edit_from_the_builder(admin, isha, body):
    """Probid 15 Dec 2026: a past package opens in the builder; Edit saves only its record, plans stay as they ran."""
    admin.post(_url(isha), body, format="json")
    cpk = ClientPackage.objects.get(client=isha, state="on")
    admin.post(_url(isha, str(cpk.id), "end"))
    cpk.refresh_from_db()
    prog = cpk.program_id
    past = admin.get(_url(isha)).json()["history"][0]
    assert past["status"] == "completed" and past["plans"]["workout"]["name"]
    r = admin.patch(_url(isha, str(cpk.id)), {"name": "Old 12 weeks", "price": "9000", "amount_paid": "8000",
                                              "note": "Paid in two parts", "service_type": past["service_type"]},
                    format="json")
    assert r.status_code == 200, r.content
    row = r.json()["history"][0]
    assert row["name"] == "Old 12 weeks" and row["note"] == "Paid in two parts" and str(row["amount_paid"]).startswith("8000")
    # the plans and dates are not part of a past package's record
    admin.patch(_url(isha, str(cpk.id)), {"program": None, "weeks": 4}, format="json")
    cpk.refresh_from_db()
    assert cpk.program_id == prog and cpk.weeks == past["weeks"]
