"""Question editor redesign (Probid 30 Nov): own scales (1–10, 0–10 with end words), date ranges and the date of
birth switch, body measurements in the unit the client picks."""
import pytest
from rest_framework.exceptions import ValidationError

from apps.checkins.models import Form, Question
from apps.checkins.serializers import QuestionSerializer
from apps.checkins.services import _clean_value

pytestmark = pytest.mark.django_db


def _ok(**d):
    s = QuestionSerializer(data={"text": "Q", **d})
    assert s.is_valid(), s.errors
    return s.validated_data


def _q(type, settings, options=None):
    form = Form.objects.create(name="T", type="survey", status="published")
    return Question.objects.create(form=form, text="Q", type=type, settings=settings, options=options or [])


def test_own_scale_keeps_its_range_and_end_words():
    d = _ok(type="scale", settings={"from": 0, "to": 10, "low": "Not at all", "high": "Very much"}, scale_labels=["a"] * 5)
    assert d["settings"] == {"from": 0, "to": 10, "low": "Not at all", "high": "Very much"} and d["scale_labels"] == []
    assert _ok(type="scale", settings={"to": 10}, metric="energy")["settings"]["to"] == 5  # a tag reads 1–5
    q = _q("scale", d["settings"])
    assert _clean_value(q, 0) == 0 and _clean_value(q, 10) == 10
    with pytest.raises(ValidationError):
        _clean_value(q, 11)


def test_date_range_and_birth_date():
    st = _ok(type="date", settings={"mode": "range", "when": "any", "dob": True, "min_age": 18})["settings"]
    assert st["mode"] == "range" and "min_age" not in st and "dob" not in st
    q = _q("date", st)
    assert _clean_value(q, {"from": "2026-01-02", "to": "2026-01-09"}) == {"from": "2026-01-02", "to": "2026-01-09"}
    with pytest.raises(ValidationError):
        _clean_value(q, {"from": "2026-01-09", "to": "2026-01-02"})
    with pytest.raises(ValidationError):
        _clean_value(q, {"from": "2026-01-09"})
    dob = _ok(type="date", settings={"dob": True, "min_age": 14})["settings"]
    assert dob["dob"] is True and dob["min_age"] == 14
    assert "min_age" not in _ok(type="date", settings={"dob": False, "min_age": 14})["settings"]


def test_measurements_in_the_unit_the_client_picked():
    q = _q("measures", {"units": {"waist": "in"}}, options=["waist", "hips"])
    assert _clean_value(q, {"waist": 30, "hips": 38, "_unit": "in"}) == {"waist": 76.2, "hips": 96.5}
    assert _clean_value(q, {"waist": 80, "_unit": "cm"}) == {"waist": 80.0}  # the coach's inches give way
    assert _clean_value(q, {"waist": 30}) == {"waist": 76.2}  # older apps: the coach's unit


def test_scale_other_takes_the_clients_own_words():
    d = _ok(type="scale", allow_other=True, settings={"to": 5})
    assert d["allow_other"] is True
    assert _ok(type="number", allow_other=True)["allow_other"] is False
    form = Form.objects.create(name="T", type="survey", status="published")
    q = Question.objects.create(form=form, text="Q", type="scale", settings={"from": 1, "to": 5}, allow_other=True)
    assert _clean_value(q, "Other: depends on the day") == "Other: depends on the day"
    with pytest.raises(ValidationError):
        _clean_value(q, "Other: ")
    q.allow_other = False
    with pytest.raises(ValidationError):
        _clean_value(q, "Other: x y")


def test_phone_takes_each_countrys_own_length():
    """Probid 1 Dec: every country, each with its own number length (UAE 9, Singapore 8; others 6-13)."""
    from types import SimpleNamespace

    import pytest
    from rest_framework.exceptions import ValidationError

    from apps.checkins.services import _clean_phone

    q = SimpleNamespace(id=1, settings={"cc": "+91"})
    assert _clean_phone(q, "+971 50 123 4567") == "+971 501234567"
    assert _clean_phone(q, "+65 9123 4567") == "+65 91234567"
    assert _clean_phone(q, "9876543210") == "+91 9876543210"
    for bad in ("+971 50 123 456", "+65 9123 45678", "+91 12345"):
        with pytest.raises(ValidationError):
            _clean_phone(q, bad)
    assert _clean_phone(q, "+48 123 456 789") == "+48 123456789"  # not in the table: 6-13
