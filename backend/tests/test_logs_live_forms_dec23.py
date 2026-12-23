"""Probid 23 Dec 2026 (D-131): Client profile → Logs shows the daily form clients fill now (its own questions and
answers, not the old default Sleep / Energy / Mood), a weekly check-in sent early for the coming due day, and
Forms lists the daily check-in."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.checkins import schedule
from apps.checkins.models import Form, Question, Submission


def _riya():
    return User.objects.get(email="riya@example.com")


def _url(path):
    return f"/api/v1/clients/{_riya().id}/{path}"


def _new_daily():
    """A new published daily form, like Probid's "Yesterday's Daily check-in", made after the default one."""
    f = Form.objects.create(name="Yesterday's Daily check-in", type="daily", status="published")
    day = Question.objects.create(form=f, order=1, text="How was your day?", type="short", required=True)
    ate = Question.objects.create(form=f, order=2, text="Did you eat as per the plan?", type="yes_no",
                                  settings={"uid": "ate"})
    why = Question.objects.create(form=f, order=3, text="What did you eat instead?", type="short",
                                  settings={"show_if": {"uid": "ate", "is": "no"}})
    water = Question.objects.create(form=f, order=4, text="Water intake", type="multiple",
                                    options=["2L", "3L", "4L"])
    return f, day, ate, why, water


def test_daily_logs_use_the_live_forms_questions_and_answers(client_user, trainer):
    f, day, ate, why, water = _new_daily()
    today = timezone.localdate()
    Submission.objects.filter(client=_riya(), form_type="daily", date=today).delete()
    r = client_user.post("/api/v1/me/submissions/", {
        "form": str(f.id), "date": today.isoformat(),
        "answers": {str(day.id): "Good", str(ate.id): "no", str(why.id): "Pizza", str(water.id): ["4L"]}},
        format="json")
    assert r.status_code == 201, r.content
    d = trainer.get(_url("checkins/"), {"kind": "daily", "range": "7d"}).json()
    # columns = the new form's top questions, follow-ups left out; never the old default fields
    assert [c["label"] for c in d["columns"]] == ["How was your day?", "Did you eat as per the plan?", "Water intake"]
    row = next(x for x in d["results"] if x["date"] == today.isoformat())
    assert row["cells"] == {str(day.id): "Good", str(ate.id): "No", str(water.id): "4L"}
    # the drawer gets every answer, the follow-up too
    assert {"q": "What did you eat instead?", "a": "Pizza"} in row["answers"]
    # a day not sent has no cells
    miss = [x for x in d["results"] if x["id"] is None]
    assert all(x["cells"] == {} and x["answers"] == [] for x in miss)


def test_older_form_answers_fill_the_same_question_by_words(client_user, trainer):
    """A day sent on the old form still shows its answer under a new question with the same words."""
    old = Submission.objects.filter(client=_riya(), form_type="daily").exclude(answers=None) \
        .prefetch_related("answers__question").order_by("-date").first()
    a = next(x for x in old.answers.all() if x.value not in (None, "", []) and x.question.type == "scale")
    f, *_ = _new_daily()
    q = Question.objects.create(form=f, order=9, text=a.question.text + " ?", type="scale")
    d = trainer.get(_url("checkins/"), {"kind": "daily", "range": "30d", "page_size": 50}).json()
    row = next(x for x in d["results"] if x["id"] == str(old.id))
    assert row["cells"].get(str(q.id)) == f"{a.value} of {(a.question.settings or {}).get('to') or 5}"


def test_weekly_sent_early_for_the_coming_due_day_shows_in_logs(client_user, trainer):
    riya = _riya()
    cur = schedule.current(riya)
    Submission.objects.filter(client=riya, form_type="weekly", date__gte=cur["due"] - timedelta(days=6)).delete()
    from apps.checkins.library import live_form

    wk = live_form("weekly")
    sub = Submission.objects.create(form=wk, form_type="weekly", client=riya, date=cur["due"], week_number=99)
    rows = trainer.get(_url("checkins/"), {"kind": "weekly", "range": "30d"}).json()["results"]
    assert rows[0]["id"] == str(sub.id) and rows[0]["date"] == cur["due"].isoformat()
    assert {r["status"] for r in rows} <= {"to_review", "reviewed", "missed"}
    # the client's own page and the coach's Logs agree on the same check-in
    mine = client_user.get("/api/v1/me/checkins/").json()
    assert str(sub.id) in str(mine)


def test_forms_tab_lists_the_daily_checkin(trainer):
    f, *_ = _new_daily()
    d = trainer.get(_url("forms/")).json()
    row = next(r for r in d["sent"] if r["key"] == "daily")
    assert row["name"] == f.name and row["status"] == "recurring"
    one = trainer.get(_url("forms/daily/")).json()
    assert one["kind"] == "daily" and one["actions"] == []
    assert [q["text"] for q in one["questions"]][:2] == ["How was your day?", "Did you eat as per the plan?"]
    # it is one form for every client: no per-client copy from here
    r = trainer.put(_url("forms/daily/questions/"), {"questions": []}, format="json")
    assert r.status_code in (400, 404, 405)
