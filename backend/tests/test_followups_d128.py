"""D-128 (Probid 23 Dec): a reason under a low rating, a detail question under a picked option, and a Steps
question that reads and writes the Steps habit."""
from datetime import timedelta

import pytest
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.accounts.models import User
from apps.checkins.models import Answer, Form, Question
from apps.checkins.review import week_steps
from apps.checkins.serializers import QuestionSerializer
from apps.checkins.services import follow_matches, steps_habit, submit
from apps.habits.models import Habit, HabitAssignment, HabitLog


def _rating_form():
    form = Form.objects.create(name="Week", type="survey", status="published")
    rate = Question.objects.create(form=form, order=1, text="Nutrition consistency", type="scale", required=True,
                                   settings={"from": 1, "to": 10, "uid": "nut"})
    why = Question.objects.create(form=form, order=2, text="Why is it below 80%?", type="short", required=True,
                                  settings={"show_if": {"uid": "nut", "below": 8}})
    return form, rate, why


def test_a_rating_below_the_cut_off_needs_its_reason(db):
    riya = User.objects.get(email="riya@example.com")
    form, rate, why = _rating_form()
    s = submit(riya, form, {str(rate.id): 8})  # 8 is not below 8: no reason asked
    assert not Answer.objects.filter(submission=s, question=why).exists()
    with pytest.raises(ValidationError) as e:
        submit(riya, form, {str(rate.id): 7})
    assert str(why.id) in e.value.detail
    s = submit(riya, form, {str(rate.id): 7, str(why.id): "Two parties this week"})
    assert Answer.objects.get(submission=s, question=why).value == "Two parties this week"
    s = submit(riya, form, {str(rate.id): 9, str(why.id): "stale"})  # closed again: the old reason is dropped
    assert not Answer.objects.filter(submission=s, question=why).exists()


def _activity_form():
    form = Form.objects.create(name="Live activities", type="survey", status="published")
    acts = Question.objects.create(form=form, order=1, text="What did you do today?", type="multiple",
                                   options=["Meditation", "Sunlight", "Water on waking"], settings={"uid": "act"})
    mins = Question.objects.create(form=form, order=2, text="How many minutes?", type="short", required=True,
                                   settings={"show_if": {"uid": "act", "has": "Meditation"}})
    ml = Question.objects.create(form=form, order=3, text="How many ml?", type="number",
                                 settings={"show_if": {"uid": "act", "has": "Water on waking"}})
    return form, acts, mins, ml


def test_a_picked_option_opens_its_own_detail_question(db):
    riya = User.objects.get(email="riya@example.com")
    form, acts, mins, ml = _activity_form()
    s = submit(riya, form, {str(acts.id): ["Sunlight"], str(mins.id): "5", str(ml.id): 300})
    assert set(Answer.objects.filter(submission=s).values_list("question_id", flat=True)) == {acts.id}
    with pytest.raises(ValidationError):  # Meditation ticked: its required detail is missing
        submit(riya, form, {str(acts.id): ["Meditation", "Sunlight"]})
    s = submit(riya, form, {str(acts.id): ["Meditation", "Water on waking"], str(mins.id): "5 min, morning"})
    assert Answer.objects.get(submission=s, question=mins).value == "5 min, morning"
    assert not Answer.objects.filter(submission=s, question=ml).exists()  # optional, left empty


def test_follow_matches_each_kind():
    assert follow_matches({"is": "yes"}, True) and follow_matches({"is": "no"}, "no")
    assert follow_matches({"below": 8}, 7) and not follow_matches({"below": 8}, 8)
    assert not follow_matches({"below": 8}, None) and not follow_matches({"below": 8}, "Other: tired")
    assert follow_matches({"has": "Meditation"}, ["Sunlight", "Meditation"]) and follow_matches({"has": "A"}, "A")
    assert not follow_matches({"has": "Meditation"}, []) and not follow_matches({"has": "A"}, None)


def test_builder_keeps_below_and_has_conditions_and_uid_on_rating_and_choice():
    s = QuestionSerializer(data={"text": "Rate", "type": "scale", "settings": {"from": 1, "to": 10, "uid": "r"}})
    assert s.is_valid(), s.errors
    assert s.validated_data["settings"]["uid"] == "r"
    s = QuestionSerializer(data={"text": "Did", "type": "multiple", "options": ["A", "B"], "settings": {"uid": "m"}})
    assert s.is_valid(), s.errors
    assert s.validated_data["settings"]["uid"] == "m"
    s = QuestionSerializer(data={"text": "Why?", "type": "short", "settings": {"show_if": {"uid": "r", "below": "8"}}})
    assert s.is_valid(), s.errors
    assert s.validated_data["settings"]["show_if"] == {"uid": "r", "below": 8}
    s = QuestionSerializer(data={"text": "Mins?", "type": "short", "settings": {"show_if": {"uid": "m", "has": " A "}}})
    assert s.is_valid(), s.errors
    assert s.validated_data["settings"]["show_if"] == {"uid": "m", "has": "A"}
    s = QuestionSerializer(data={"text": "Why?", "type": "short", "settings": {"show_if": {"uid": "r", "below": 40}}})
    assert not s.is_valid()


def _steps_form(kind="daily"):
    form = Form.objects.create(name="Day", type=kind, status="draft")
    q = Question.objects.create(form=form, order=1, text="Today's steps?", type="number", metric="steps",
                                settings={"input": "field", "decimals": False})
    return form, q


def _steps_habit(client):
    h = Habit.objects.create(name="Daily steps", kind="counter", target=8000, unit="steps", icon="steps")
    HabitAssignment.objects.filter(client=client, habit__icon="steps").update(active=False)
    HabitAssignment.objects.create(habit=h, client=client)
    return h


def test_a_steps_answer_goes_to_the_steps_habit(db):
    riya = User.objects.get(email="riya@example.com")
    h = _steps_habit(riya)
    form, q = _steps_form()
    day = timezone.localdate() - timedelta(days=1)
    s = submit(riya, form, {str(q.id): 9100}, day=day)
    assert s.metrics["steps"] == 9100
    log = HabitLog.objects.get(habit=h, client=riya, date=day)
    assert log.value == 9100 and log.done  # 9,100 of 8,000
    submit(riya, form, {str(q.id): 6500}, submission=s)  # edited: the habit follows
    log.refresh_from_db()
    assert log.value == 6500 and not log.done
    with pytest.raises(ValidationError):
        submit(riya, form, {str(q.id): 12.5})


def test_steps_without_a_habit_stay_in_the_check_in_and_the_week_reads_them(db):
    riya = User.objects.get(email="riya@example.com")
    HabitAssignment.objects.filter(client=riya).update(active=False)
    assert steps_habit(riya) is None
    form, q = _steps_form()
    today = timezone.localdate()
    monday = today - timedelta(days=30)
    HabitLog.objects.filter(client=riya, date__range=(monday, monday + timedelta(days=6))).delete()
    submit(riya, form, {str(q.id): 6000}, day=monday)
    submit(riya, form, {str(q.id): 8000}, day=monday + timedelta(days=1))
    assert not HabitLog.objects.filter(client=riya, date=monday).exists()
    assert week_steps(riya, monday, monday + timedelta(days=6)) == 7000


def test_weekly_page_sends_the_week_steps_a_day(db):
    from tests.conftest import login

    riya = User.objects.get(email="riya@example.com")
    c = login("riya@example.com")
    r = c.get("/api/v1/me/checkins/")
    assert r.status_code == 200, r.content
    assert "steps_avg" in r.json()["weekly"]
    assert r.json()["weekly"]["steps_avg"] is None or isinstance(r.json()["weekly"]["steps_avg"], int)
    assert riya  # same client
