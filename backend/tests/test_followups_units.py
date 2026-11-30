"""Probid 30 Nov: Yes / No follow-up questions (shown and required only on Yes) and a unit per number question."""
from decimal import Decimal

import pytest
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.accounts.models import User
from apps.checkins.models import Answer, Form, Question, WeightLog
from apps.checkins.serializers import QuestionSerializer
from apps.checkins.services import submit


def _form():
    form = Form.objects.create(name="Health", type="survey", status="published")
    yes = Question.objects.create(form=form, order=1, text="Do you take supplements?", type="yes_no",
                                  required=True, settings={"uid": "sup"})
    which = Question.objects.create(form=form, order=2, text="Which ones?", type="short", required=True,
                                    settings={"show_if": {"uid": "sup", "is": "yes"}})
    return form, yes, which


def test_a_follow_up_is_required_only_on_yes(db):
    riya = User.objects.get(email="riya@example.com")
    form, yes, which = _form()
    s = submit(riya, form, {str(yes.id): False})  # No: the follow-up is not asked
    assert not Answer.objects.filter(submission=s, question=which).exists()
    with pytest.raises(ValidationError):
        submit(riya, form, {str(yes.id): True})  # Yes: now it needs an answer
    s = submit(riya, form, {str(yes.id): "yes", str(which.id): "Whey"})
    assert Answer.objects.get(submission=s, question=which).value == "Whey"
    s = submit(riya, form, {str(yes.id): False, str(which.id): "stale"})  # an answer to a hidden one is dropped
    assert not Answer.objects.filter(submission=s, question=which).exists()


def test_builder_keeps_uid_show_if_and_unit():
    s = QuestionSerializer(data={"text": "Supplements?", "type": "yes_no", "settings": {"uid": "sup"}})
    assert s.is_valid(), s.errors and s.validated_data["settings"] == {"uid": "sup"}
    s = QuestionSerializer(data={"text": "Which?", "type": "short", "settings": {"show_if": {"uid": "sup"}}})
    assert s.is_valid() and s.validated_data["settings"] == {"show_if": {"uid": "sup", "is": "yes"}}
    s = QuestionSerializer(data={"text": "Weight", "type": "number", "metric": "weight", "settings": {"unit": "lb"}})
    assert s.is_valid() and s.validated_data["settings"]["unit"] == "lb"
    s = QuestionSerializer(data={"text": "Weight", "type": "number", "metric": "weight", "settings": {"unit": "in"}})
    assert s.is_valid() and "unit" not in s.validated_data["settings"]
    s = QuestionSerializer(data={"text": "Neck", "type": "number", "metric": "neck", "settings": {"unit": "in"}})
    assert s.is_valid() and s.validated_data["settings"]["unit"] == "in"


def test_a_weight_asked_in_lb_is_kept_in_kg(db):
    riya = User.objects.get(email="riya@example.com")
    form = Form.objects.create(name="Weigh", type="survey", status="published")
    q = Question.objects.create(form=form, order=1, text="Weight (lb)", type="number", metric="weight",
                                settings={"unit": "lb"})
    s = submit(riya, form, {str(q.id): "150"})
    assert Answer.objects.get(submission=s, question=q).value == 150  # the answer as typed
    assert WeightLog.objects.get(client=riya, date=timezone.localdate()).weight_kg == Decimal("68.0")
