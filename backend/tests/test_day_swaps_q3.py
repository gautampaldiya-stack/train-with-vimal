"""Tracker Q3 (Probid 1 Dec): swap two days of this week, for that week only. The client swaps today with a later
day (Train → ⋯ → Swap day); Vimal and the coach swap any two days from today; the plan stays the same; the Train
strip, today's workout and adherence follow the swap; swaps and undos go in the activity log."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.accounts.models import User
from apps.activity.models import ActivityEvent
from apps.clients.metrics import active_program, planned_workout_days, program_day_for
from apps.training.models import DaySwap, WorkoutLog


def _riya():
    return User.objects.get(email="riya@example.com")


@pytest.fixture
def week(db):
    """Riya with nothing logged this week, and a later day this week whose plan differs from today's."""
    riya = _riya()
    today = timezone.localdate()
    sunday = today + timedelta(days=6 - today.weekday())
    if today == sunday:
        pytest.skip("Sunday: no later day this week")
    WorkoutLog.objects.filter(client=riya, date__gte=today - timedelta(days=today.weekday())).delete()
    pa = active_program(riya, today)
    assert pa is not None
    mine = program_day_for(pa, today)
    later = [today + timedelta(days=i) for i in range(1, (sunday - today).days + 1)]
    # two rest days can not be swapped (nothing to swap), so one of the two must have a workout (a Saturday test
    # run found only Sunday's rest day left)
    from apps.training.swaps import _has_workout

    other = next((d for d in later if program_day_for(pa, d) != mine
                  and (_has_workout(mine) or _has_workout(program_day_for(pa, d)))), None)
    if other is None:
        pytest.skip("no later day this week makes a real swap")
    return riya, today, other, pa


def test_client_swaps_today_with_a_later_day(client_user, week, django_capture_on_commit_callbacks):
    riya, today, other, pa = week
    before_today, before_other = program_day_for(pa, today), program_day_for(pa, other)
    with django_capture_on_commit_callbacks(execute=True):
        r = client_user.post("/api/v1/me/train/swaps/", {"date": str(today), "to": str(other)}, format="json")
    assert r.status_code == 201, r.content
    assert program_day_for(pa, today) == before_other and program_day_for(pa, other) == before_today
    days = {d["date"]: d for d in r.json()["days"]}
    assert days[str(today)]["swap"]["with"] == str(other)
    train = client_user.get("/api/v1/me/train/").json()
    row = next(x for x in train["strip"] if x["date"] == str(today))
    assert row["swapped_with"] == str(other)
    assert ActivityEvent.objects.filter(client=riya, verb="swapped workout days").exists()
    # undo
    sid = days[str(today)]["swap"]["id"]
    assert client_user.delete(f"/api/v1/me/train/swaps/{sid}/").status_code == 200
    assert not DaySwap.objects.filter(client=riya).exists()
    assert program_day_for(pa, today) == before_today


def test_client_rules(client_user, week):
    riya, today, other, pa = week
    url = "/api/v1/me/train/swaps/"
    # not with a day that has passed, not with next week, not the same day
    assert client_user.post(url, {"date": str(today), "to": str(today)}, format="json").status_code == 400
    assert client_user.post(url, {"date": str(today), "to": str(today + timedelta(days=7))}, format="json").status_code == 400
    if today.weekday() > 0:
        r = client_user.post(url, {"date": str(today - timedelta(days=1)), "to": str(other)}, format="json")
        assert r.status_code == 400
    # a client swaps today, not two later days
    nxt = [today + timedelta(days=i) for i in range(1, 7 - today.weekday())]
    if len(nxt) >= 2:
        r = client_user.post(url, {"date": str(nxt[0]), "to": str(nxt[1])}, format="json")
        assert r.status_code == 400
    # a day with a workout logged can't be swapped
    WorkoutLog.objects.create(client=riya, date=today, status="completed")
    r = client_user.post(url, {"date": str(today), "to": str(other)}, format="json")
    assert r.status_code == 400 and "logged" in r.json()["error"]["message"]


def test_coach_swaps_and_adherence_follows(trainer, week):
    riya, today, other, pa = week
    planned = set(planned_workout_days(pa, today, other))
    r = trainer.post(f"/api/v1/clients/{riya.id}/swaps/", {"date": str(other), "to": str(today)}, format="json")
    assert r.status_code == 201, r.content
    s = DaySwap.objects.get(client=riya)
    assert (s.first, s.second, s.by.email) == (today, other, "aman@trainwithvimal.com")
    after = set(planned_workout_days(pa, today, other))
    assert (today in after) == (other in planned) and (other in after) == (today in planned)
    # a second swap with one of those days is refused until the first is undone
    assert trainer.post(f"/api/v1/clients/{riya.id}/swaps/", {"date": str(today), "to": str(other)},
                        format="json").status_code == 400
    assert trainer.delete(f"/api/v1/clients/{riya.id}/swaps/{s.id}/").status_code == 200


def test_trainer_cannot_swap_someone_elses_client(trainer, db):
    other = User.objects.filter(role="client").exclude(client_profile__trainer__email="aman@trainwithvimal.com").first()
    today = timezone.localdate()
    r = trainer.post(f"/api/v1/clients/{other.id}/swaps/", {"date": str(today), "to": str(today)}, format="json")
    assert r.status_code == 404


def test_client_cannot_undo_the_coachs_swap(trainer, client_user, week):
    riya, today, other, pa = week
    r = trainer.post(f"/api/v1/clients/{riya.id}/swaps/", {"date": str(today), "to": str(other)}, format="json")
    assert r.status_code == 201, r.content
    mine = client_user.get("/api/v1/me/train/swaps/").json()
    row = next(d for d in mine["days"] if d["date"] == str(today))
    assert row["swap"]["by_coach"] is True
    assert client_user.delete(f"/api/v1/me/train/swaps/{row['swap']['id']}/").status_code == 403
    assert trainer.delete(f"/api/v1/clients/{riya.id}/swaps/{row['swap']['id']}/").status_code == 200


# ---------------------------------------------------------------- later weeks (Probid 11 Dec 2026)
def _next_week_pair(riya):
    """Two days of next week that make a real swap for Riya (different plan, at least one workout)."""
    from apps.training.swaps import _has_workout

    today = timezone.localdate()
    monday = today - timedelta(days=today.weekday()) + timedelta(days=7)
    days = [monday + timedelta(days=i) for i in range(7)]
    for a in days:
        for b in days:
            if a < b:
                pa, pb = active_program(riya, a), active_program(riya, b)
                da, db_ = program_day_for(pa, a), program_day_for(pb, b)
                if (pa or pb) and da != db_ and (_has_workout(da) or _has_workout(db_)):
                    return a, b
    pytest.skip("next week has no two days that make a real swap")


def test_coach_swaps_two_days_of_a_later_week(trainer, client_user, django_capture_on_commit_callbacks):
    riya = _riya()
    a, b = _next_week_pair(riya)
    before_a = program_day_for(active_program(riya, a), a)
    before_b = program_day_for(active_program(riya, b), b)
    # the picker shows that week when asked, this week otherwise
    page = trainer.get(f"/api/v1/clients/{riya.id}/swaps/", {"week": str(a)}).json()
    assert page["week"] == str(a - timedelta(days=a.weekday())) and len(page["days"]) == 7
    assert page["weeks_ahead"] >= 1 and not any(d["past"] for d in page["days"])
    today = timezone.localdate()
    assert trainer.get(f"/api/v1/clients/{riya.id}/swaps/").json()["week"] == str(today - timedelta(days=today.weekday()))
    with django_capture_on_commit_callbacks(execute=True):
        r = trainer.post(f"/api/v1/clients/{riya.id}/swaps/", {"date": str(a), "to": str(b)}, format="json")
    assert r.status_code == 201, r.content
    # the answer is that week again, with the swap on both days
    days = {d["date"]: d for d in r.json()["days"]}
    assert days[str(a)]["swap"]["with"] == str(b) and days[str(b)]["swap"]["with"] == str(a)
    assert program_day_for(active_program(riya, a), a) == before_b
    assert program_day_for(active_program(riya, b), b) == before_a
    # this week is untouched
    assert not any(d["swap"] for d in trainer.get(f"/api/v1/clients/{riya.id}/swaps/").json()["days"])
    # undo answers with that week too
    sid = days[str(a)]["swap"]["id"]
    u = trainer.delete(f"/api/v1/clients/{riya.id}/swaps/{sid}/")
    assert u.status_code == 200 and u.json()["week"] == page["week"] and not DaySwap.objects.filter(client=riya).exists()


def test_later_week_rules(trainer, client_user):
    from apps.training.swaps import WEEKS_AHEAD

    riya = _riya()
    a, b = _next_week_pair(riya)
    url = f"/api/v1/clients/{riya.id}/swaps/"
    # the client swaps in this week only
    r = client_user.post("/api/v1/me/train/swaps/", {"date": str(a), "to": str(b)}, format="json")
    assert r.status_code == 400 and "this week" in r.json()["error"]["message"]
    # two different weeks never trade
    r = trainer.post(url, {"date": str(a), "to": str(b + timedelta(days=7))}, format="json")
    assert r.status_code == 400 and "same week" in r.json()["error"]["message"]
    # too far ahead
    far = a + timedelta(days=7 * (WEEKS_AHEAD + 1))
    r = trainer.post(url, {"date": str(far), "to": str(far + timedelta(days=1))}, format="json")
    assert r.status_code == 400
    # a week out of reach (or a bad date) shows this week
    today = timezone.localdate()
    this_monday = str(today - timedelta(days=today.weekday()))
    assert trainer.get(url, {"week": str(far)}).json()["week"] == this_monday
    assert trainer.get(url, {"week": "nope"}).json()["week"] == this_monday
    assert trainer.get(url, {"week": str(today - timedelta(days=14))}).json()["week"] == this_monday
    assert not DaySwap.objects.filter(client=riya).exists()
