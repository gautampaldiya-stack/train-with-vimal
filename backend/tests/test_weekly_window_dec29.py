"""Probid 29 Dec 2026 (D-133): the weekly check-in opens only on its day (Settings → Weekly check-in, default Sunday
12:00 am) and stays open for the admin's number of days (default 2: Sunday and Monday); then the next one shows,
locked. Forms and Logs show the same dates: Logs says when it was really sent, a coach's "Send now" copy is linked
to the check-in the client sent, Forms shows the client's own day. Week numbers start again with each plan."""
from datetime import datetime, time, timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.checkins import schedule
from apps.checkins.models import FormRequest, Submission
from apps.gym.models import GymSettings


def _riya():
    return User.objects.get(email="riya@example.com")


def _rules(weekday, days=2, opens=time(0, 0)):
    g = GymSettings.load()
    g.weekly_weekday, g.weekly_open_days, g.weekly_open_time = weekday, days, opens
    g.save()


def _answers(form):
    out = {}
    for q in form["questions"]:
        if q["metric"] == "weight":
            out[str(q["id"])] = 66.0
        elif q["type"] == "scale":
            out[str(q["id"])] = 3
        elif q["options"]:
            out[str(q["id"])] = q["options"][0]
        elif q["type"] in ("short", "long"):
            out[str(q["id"])] = "All good"
    return out


def test_window_follows_the_admin_setting(db):
    riya = _riya()
    today = timezone.localdate()
    _rules(today.weekday())  # opens today, for today and tomorrow
    cur = schedule.current(riya, today)
    assert cur["due"] == today and cur["open"] and cur["closes"] == today + timedelta(days=1)
    assert schedule.current(riya, today + timedelta(days=1))["open"]  # the last day
    nxt = schedule.current(riya, today + timedelta(days=2))
    assert nxt["due"] == today + timedelta(days=7) and not nxt["open"]
    _rules(today.weekday(), days=1)  # one day only: tomorrow is already the next week's, locked
    assert not schedule.current(riya, today + timedelta(days=1))["open"]
    # opens at 6 pm: before that it is locked on its own day, then open
    _rules(today.weekday(), opens=time(18, 0))
    morning = timezone.make_aware(datetime.combine(today, time(9, 0)))
    evening = timezone.make_aware(datetime.combine(today, time(19, 0)))
    assert not schedule.current(riya, now=morning)["open"] and schedule.current(riya, now=evening)["open"]
    assert schedule.window_text(6, 2) == "Sunday or Monday"
    assert schedule.window_text(6, 3, time(18, 0)) == "Sunday from 6:00 pm to Tuesday"


def test_locked_check_in_is_refused_and_open_one_is_stored_on_its_day(client_user):
    riya = _riya()
    today = timezone.localdate()
    Submission.objects.filter(client=riya, form_type="weekly", date__gte=today - timedelta(days=7)).delete()
    _rules((today.weekday() + 2) % 7)  # opens in 2 days
    d = client_user.get("/api/v1/me/checkins/").json()["weekly"]
    assert d["open"] is False and d["opens_at"] and d["window"]
    r = client_user.post("/api/v1/me/submissions/", {"form": d["form"]["id"], "answers": _answers(d["form"])},
                         format="json")
    assert r.status_code == 400 and "opens" in r.json()["error"]["message"]
    _rules((today.weekday() - 1) % 7)  # opened yesterday: today is the last day
    d = client_user.get("/api/v1/me/checkins/").json()["weekly"]
    assert d["open"] is True and d["late"] is True
    r = client_user.post("/api/v1/me/submissions/", {"form": d["form"]["id"], "answers": _answers(d["form"])},
                         format="json")
    assert r.status_code == 201, r.content
    assert r.json()["date"] == (today - timedelta(days=1)).isoformat()


def test_settings_save_the_window_admin_only(admin, trainer):
    r = admin.patch("/api/v1/settings/gym/", {"weekly_weekday": 0, "weekly_open_time": "06:00",
                                              "weekly_open_days": 3}, format="json")
    assert r.status_code == 200, r.content
    assert r.json()["weekly_weekday"] == 0 and r.json()["weekly_open_days"] == 3
    assert r.json()["weekly_open_time"].startswith("06:00")
    assert admin.patch("/api/v1/settings/gym/", {"weekly_open_days": 4}, format="json").status_code == 400
    assert admin.patch("/api/v1/settings/gym/", {"weekly_weekday": 7}, format="json").status_code == 400
    assert admin.patch("/api/v1/settings/gym/", {"weekly_open_time": "06:15"}, format="json").status_code == 400
    assert trainer.patch("/api/v1/settings/gym/", {"weekly_weekday": 1}, format="json").status_code == 403


def test_send_now_copy_gets_the_answers_and_logs_show_the_sent_time(client_user, trainer):
    riya = _riya()
    today = timezone.localdate()
    Submission.objects.filter(client=riya, form_type="weekly", date__gte=today - timedelta(days=7)).delete()
    _rules(today.weekday())
    base = f"/api/v1/clients/{riya.id}/forms/"
    r = trainer.post(f"{base}weekly/send_now/", {}, format="json")
    assert r.status_code == 200, r.content
    key = r.json()["key"]
    d = client_user.get("/api/v1/me/checkins/").json()["weekly"]
    r = client_user.post("/api/v1/me/submissions/", {"form": d["form"]["id"], "answers": _answers(d["form"])},
                         format="json")
    assert r.status_code == 201, r.content
    sub = Submission.objects.get(id=r.json()["id"])
    req = FormRequest.objects.get(id=key.split(":")[1])
    assert req.filled_at is not None and sub.request_id == req.id
    detail = trainer.get(f"{base}{key}/").json()
    assert detail["submission_id"] == str(sub.id) and detail["sections"][0]["rows"]
    assert "for " not in detail["cap"]  # sent on its due day: one date
    # Forms list: the client's own day, not a fixed "Every Sunday"
    rows = trainer.get(base).json()["sent"]
    weekly = next(x for x in rows if x.get("kind") == "weekly")
    assert weekly["sub"].startswith(f"Every {schedule.DAY_NAMES[today.weekday()]}")
    # Logs: the row has the real sent time and the card line the client's day and open days
    logs = trainer.get(f"/api/v1/clients/{riya.id}/checkins/", {"kind": "weekly", "range": "30d"}).json()
    row = next(x for x in logs["results"] if x["id"] == str(sub.id))
    assert row["sent_at"] and row["date"] == today.isoformat()
    assert logs["sub"].startswith(f"Every {schedule.DAY_NAMES[today.weekday()]} · filled ")


def test_week_numbers_start_again_with_a_new_plan_and_logs_mark_it(client_user, trainer):
    from apps.checkins.services import week_number
    from apps.checkins.staff_logs import mark_new_plans
    from apps.training.models import AssignmentStatus, ProgramAssignment

    riya = _riya()
    today = timezone.localdate()
    pa = ProgramAssignment.objects.filter(client=riya, status=AssignmentStatus.ACTIVE).order_by("-start_date").first()
    assert pa is not None
    old_start, new_start = today - timedelta(weeks=10), today - timedelta(days=3)
    old = ProgramAssignment.objects.create(client=riya, program=pa.program, start_date=old_start,
                                           end_date=new_start - timedelta(days=1), status=AssignmentStatus.ENDED)
    ProgramAssignment.objects.filter(id=pa.id).update(start_date=new_start)
    assert week_number(riya, today) == 1
    # an old week keeps its number from the plan it ran in, not from the new one or the client start
    assert week_number(riya, new_start - timedelta(days=1)) == ((new_start - timedelta(days=1)) - old_start).days // 7 + 1
    rows = [{"date": today}, {"date": new_start - timedelta(days=2)}]
    mark_new_plans(riya, rows)
    assert rows[0]["new_plan"]["start"] == new_start and "new_plan" not in rows[1]
    assert old.id  # kept
