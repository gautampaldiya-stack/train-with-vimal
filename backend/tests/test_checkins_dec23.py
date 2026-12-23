"""Probid 23 Dec 2026: each day's daily check-in keeps its own answers, optional questions can stay empty, and
whole-number questions (Steps always, any Number set to "Whole number") keep whole numbers."""
from datetime import timedelta
from importlib import import_module

import pytest
from django.apps import apps as django_apps
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.accounts.models import User
from apps.checkins.library import live_form
from apps.checkins.models import Answer, Form, Question, Submission
from apps.checkins.services import is_whole, number_text, submit


def _daily_extra():
    """The live daily form with optional questions like Probid's: steps, a number, a Yes / No with a follow-up,
    a long answer."""
    f = live_form("daily")
    n = f.questions.count()
    steps = Question.objects.create(form=f, order=n + 1, text="Steps", type="number", metric="steps",
                                    settings={"input": "field"})
    water = Question.objects.create(form=f, order=n + 2, text="Water litres", type="number", settings={"input": "field"})
    trained = Question.objects.create(form=f, order=n + 3, text="Did you train?", type="yes_no", settings={"uid": "tr"})
    how = Question.objects.create(form=f, order=n + 4, text="How long?", type="short", required=True,
                                  settings={"show_if": {"uid": "tr", "is": "yes"}})
    note = Question.objects.create(form=f, order=n + 5, text="Anything else", type="long")
    return f, steps, water, trained, how, note


def _base(f):
    out = {}
    for q in f.questions.filter(is_removed=False, required=True):
        if q.metric == "weight":
            out[str(q.id)] = 68.4
        elif q.type == "scale":
            out[str(q.id)] = 3
        elif q.options:
            out[str(q.id)] = q.options[0]
    return out


def _page(c, **params):
    r = c.get("/api/v1/me/checkins/", params)
    assert r.status_code == 200, r.content
    return r.json()


def test_yesterday_and_today_keep_their_own_answers(client_user):
    f, steps, water, *_ = _daily_extra()
    today = timezone.localdate()
    y = today - timedelta(days=1)
    Submission.objects.filter(client__email="riya@example.com", form_type="daily", date__in=[y, today]).delete()
    a_today = {**_base(f), str(steps.id): 9000, str(water.id): 2.5}
    a_y = {**_base(f), str(steps.id): 4000}
    for day, a in ((today, a_today), (y, a_y)):
        r = client_user.post("/api/v1/me/submissions/", {"form": str(f.id), "answers": a, "date": day.isoformat()},
                             format="json")
        assert r.status_code == 201, r.content
    sent_y = _page(client_user, day=y.isoformat())["daily"]["sent"]
    sent_t = _page(client_user, day=today.isoformat())["daily"]["sent"]
    assert sent_y["date"] == y.isoformat() and sent_t["date"] == today.isoformat()
    assert sent_y["answers"][str(steps.id)] == 4000 and str(water.id) not in sent_y["answers"]
    assert sent_t["answers"][str(steps.id)] == 9000 and sent_t["answers"][str(water.id)] == 2.5
    # a second send for the same day is refused, never stored on another day
    r = client_user.post("/api/v1/me/submissions/", {"form": str(f.id), "answers": a_y, "date": y.isoformat()},
                         format="json")
    assert r.status_code == 400


def test_optional_questions_can_stay_empty(client_user):
    f, steps, water, trained, how, note = _daily_extra()
    today = timezone.localdate()
    Submission.objects.filter(client__email="riya@example.com", form_type="daily", date=today).delete()
    # only the required ones; the follow-up of an unanswered (or No) Yes / No is not asked, so not required
    a = {**_base(f), str(water.id): "", str(note.id): "", str(trained.id): None}
    r = client_user.post("/api/v1/me/submissions/", {"form": str(f.id), "answers": a, "date": today.isoformat()},
                         format="json")
    assert r.status_code == 201, r.content
    sid = r.json()["id"]
    r = client_user.patch(f"/api/v1/me/submissions/{sid}/", {"answers": {**a, str(trained.id): False}}, format="json")
    assert r.status_code == 200, r.content
    # Yes opens the required follow-up
    r = client_user.patch(f"/api/v1/me/submissions/{sid}/", {"answers": {**a, str(trained.id): True}}, format="json")
    assert r.status_code == 400 and str(how.id) in r.json()["error"]["fields"]


def test_whole_number_questions_keep_whole_numbers(db):
    riya = User.objects.get(email="riya@example.com")
    form = Form.objects.create(name="Numbers", type="survey", status="published")
    steps = Question.objects.create(form=form, order=1, text="Steps", type="number", metric="steps", settings={})
    days = Question.objects.create(form=form, order=2, text="Days", type="number", settings={"decimals": False})
    litres = Question.objects.create(form=form, order=3, text="Litres", type="number", settings={})
    assert is_whole(steps) and is_whole(days) and not is_whole(litres)
    s = submit(riya, form, {str(steps.id): "8500", str(days.id): 4.0, str(litres.id): 2.5})
    got = dict(Answer.objects.filter(submission=s).values_list("question_id", "value"))
    assert got[steps.id] == 8500 and type(got[steps.id]) is int
    assert got[days.id] == 4 and type(got[days.id]) is int
    assert got[litres.id] == 2.5
    with pytest.raises(ValidationError):
        submit(riya, form, {str(days.id): 4.5})
    assert number_text(8500.0) == "8500" and number_text(2.5) == "2.5"


def test_old_steps_answers_lose_the_point_zero(db):
    riya = User.objects.get(email="riya@example.com")
    form = Form.objects.create(name="Old", type="survey", status="published")
    steps = Question.objects.create(form=form, order=1, text="Steps", type="number", metric="steps")
    litres = Question.objects.create(form=form, order=2, text="Litres", type="number")
    s = Submission.objects.create(form=form, form_type="survey", client=riya, date=timezone.localdate(), metrics={})
    a = Answer.objects.create(submission=s, question=steps, value=8500.0)
    b = Answer.objects.create(submission=s, question=litres, value=3.0)
    import_module("apps.checkins.migrations.0014_whole_number_answers").whole_answers(django_apps, None)
    a.refresh_from_db()
    b.refresh_from_db()
    assert a.value == 8500 and type(a.value) is int
    assert b.value == 3.0  # a decimal question keeps what it had
