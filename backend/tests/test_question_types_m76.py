"""M76 (Probid 30 Nov, plan OK'd): question types done well, the same for check-ins and onboarding. Option cards
with subtitle / icon / hint, an exclusive None and pick limits, follow-ups on No as well as Yes, number compare
(goal weight vs weight), whole numbers and max digits, date and phone types, and an answered question keeps its
type in the builder."""
import pytest
from rest_framework.exceptions import ValidationError

from apps.accounts.models import User
from apps.checkins import library
from apps.checkins.models import Answer, Form, Question
from apps.checkins.serializers import QuestionSerializer
from apps.checkins.services import submit


@pytest.fixture
def riya(db):
    return User.objects.get(email="riya@example.com")


def _ok(**d):
    s = QuestionSerializer(data={"text": "Q", **d})
    assert s.is_valid(), s.errors
    return s.validated_data["settings"]


def test_option_details_are_kept_in_order_and_old_subs_still_read():
    st = _ok(type="single", options=["Gym", "Home"],
             settings={"opts": [{"sub": "With machines", "icon": "dumbbell", "hint": "Bring shoes"}, {}]})
    assert st["opts"] == [{"sub": "With machines", "icon": "dumbbell", "hint": "Bring shoes"}, {}]
    assert st["subs"] == {"Gym": "With machines"}
    assert _ok(type="single", options=["A", "B"], settings={"subs": {"B": "Bee"}})["opts"] == [{}, {"sub": "Bee"}]
    assert _ok(type="dropdown", options=["A", "B"], settings={"opts": [{"icon": "x", "sub": "s"}, {}]})["opts"][0] == {"sub": "s"}
    bad = QuestionSerializer(data={"text": "Q", "type": "single", "options": ["A", "B"], "settings": {"opts": [{}]}})
    assert not bad.is_valid()


def test_multiple_none_goes_alone_and_pick_limits(riya):
    form = Form.objects.create(name="Health", type="survey", status="published")
    q = Question.objects.create(form=form, text="Injuries?", type="multiple", options=["Knee", "Back", "None"],
                                settings=_ok(type="multiple", options=["Knee", "Back", "None"],
                                             settings={"opts": [{}, {}, {"none": True}], "max_picks": 1}))
    with pytest.raises(ValidationError):
        submit(riya, form, {str(q.id): ["Knee", "None"]})
    with pytest.raises(ValidationError):
        submit(riya, form, {str(q.id): ["Knee", "Back"]})
    s = submit(riya, form, {str(q.id): ["None"]})
    assert Answer.objects.get(submission=s, question=q).value == ["None"]


def test_a_follow_up_can_hang_on_no(riya):
    form = Form.objects.create(name="Health", type="survey", status="published")
    yn = Question.objects.create(form=form, order=1, text="Cleared by a doctor?", type="yes_no", settings={"uid": "doc"})
    why = Question.objects.create(form=form, order=2, text="Why not?", type="short", required=True,
                                  settings=_ok(type="short", settings={"show_if": {"uid": "doc", "is": "no"}}))
    submit(riya, form, {str(yn.id): True})  # Yes: not asked
    with pytest.raises(ValidationError):
        submit(riya, form, {str(yn.id): False})
    s = submit(riya, form, {str(yn.id): False, str(why.id): "Waiting for tests"})
    assert Answer.objects.get(submission=s, question=why).value == "Waiting for tests"


def test_goal_weight_is_compared_with_weight(riya):
    form = Form.objects.create(name="Goal", type="survey", status="published")
    w = Question.objects.create(form=form, order=1, text="Weight", type="number", settings=_ok(type="number", settings={"uid": "w"}))
    g = Question.objects.create(form=form, order=2, text="Goal weight", type="number",
                                settings=_ok(type="number", settings={"compare": {"uid": "w", "rule": "less"}}))
    with pytest.raises(ValidationError) as e:
        submit(riya, form, {str(w.id): 80, str(g.id): 85})
    assert "less than weight" in str(e.value)
    submit(riya, form, {str(w.id): 80, str(g.id): 75})


def test_whole_numbers_and_max_digits(riya):
    form = Form.objects.create(name="N", type="survey", status="published")
    q = Question.objects.create(form=form, text="Steps", type="number",
                                settings=_ok(type="number", settings={"input": "field", "decimals": False, "digits": 5}))
    with pytest.raises(ValidationError):
        submit(riya, form, {str(q.id): "12.5"})
    with pytest.raises(ValidationError):
        submit(riya, form, {str(q.id): "123456"})
    submit(riya, form, {str(q.id): "12000"})


def test_date_and_phone_types(riya):
    form = Form.objects.create(name="About", type="survey", status="published")
    dob = Question.objects.create(form=form, order=1, text="Date of birth", type="date",
                                  settings=_ok(type="date", settings={"min_age": 14}))
    ph = Question.objects.create(form=form, order=2, text="Phone", type="phone", settings=_ok(type="phone", settings={}))
    with pytest.raises(ValidationError):
        submit(riya, form, {str(dob.id): "2099-01-01"})
    with pytest.raises(ValidationError):
        submit(riya, form, {str(dob.id): "2020-01-01"})  # under 14
    with pytest.raises(ValidationError):
        submit(riya, form, {str(dob.id): "1995-05-04", str(ph.id): "12345"})
    s = submit(riya, form, {str(dob.id): "1995-05-04", str(ph.id): "98765 43210"})
    assert Answer.objects.get(submission=s, question=ph).value == "+91 9876543210"
    assert Answer.objects.get(submission=s, question=dob).value == "1995-05-04"


def test_an_answered_question_keeps_its_type_and_the_builder_sees_counts(riya):
    form = Form.objects.create(name="Diet", type="survey", status="draft")
    q = Question.objects.create(form=form, text="Diet?", type="single", options=["Veg", "Non-veg"])
    submit(riya, form, {str(q.id): "Veg"})
    assert library.answer_counts(form)[q.id] == {"n": 1, "options": {"Veg": 1}}
    with pytest.raises(ValidationError):
        library.save_builder(form, [{"id": q.id, "text": "Diet?", "type": "short", "options": [], "settings": {}}])
    library.save_builder(form, [{"id": q.id, "text": "Your diet?", "type": "single", "options": ["Veg", "Vegan"],
                                 "settings": {}}])
    assert Question.objects.get(id=q.id).text == "Your diet?"


def test_onboarding_takes_the_admin_option_order_and_looks_and_checks_extras(riya):
    """The onboarding questionnaire uses the same types (M76): the admin's order, subtitle, icon and hint of a
    profile question's options reach the setup steps, and extra questions are checked like any form question."""
    from apps.clients import onboarding

    form = onboarding.questionnaire()
    assert form is not None
    q = form.questions.get(profile_key="experience")
    opts = list(reversed(q.options))
    meta = [{"sub": "Just starting", "icon": "star", "hint": "We start light"} if o == q.options[0] else {} for o in opts]
    library.save_builder(form, [{**library.question_dict(x), **({"options": opts, "settings": {"opts": meta}} if x.id == q.id else {})}
                                for x in form.questions.filter(is_removed=False)])
    library.publish(form)
    field = next(f for f in onboarding.setup_fields(onboarding.form_questions()[0]) if f["key"] == "experience")
    assert [o["label"] for o in field["options"]] == opts
    first = next(o for o in field["options"] if o["label"] == q.options[0])
    assert (first["line"], first["icon"], first["hint"]) == ("Just starting", "star", "We start light")
    assert Question.objects.get(id=q.id).options == opts  # a profile question can be reordered

    Question.objects.create(form=form, order=200, text="Your emergency contact", type="phone", required=True,
                            settings={"cc": "+91"})
    _, errors = onboarding.check_step("agree", {"terms": True, "extra": {}}, riya)
    assert any("required" in str(m).lower() for m in errors.values())
    extra_id = Question.objects.get(form=form, text="Your emergency contact").id
    _, errors = onboarding.check_step("agree", {"terms": True, "extra": {str(extra_id): "123"}}, riya)
    assert f"q{extra_id}" in errors
    clean, errors = onboarding.check_step("agree", {"terms": True, "extra": {str(extra_id): "98765 43210"}}, riya)
    assert f"q{extra_id}" not in errors and clean["extra"][str(extra_id)] == "+91 9876543210"


def test_profile_option_can_be_renamed_and_keeps_its_value(riya):
    """Probid 1 Dec: a profile question's options can be renamed. The value (what fills the profile) stays; the new
    words go in settings.opts[i].label and are what the setup step shows."""
    from apps.clients import onboarding

    form = onboarding.questionnaire()
    q = form.questions.get(profile_key="experience")
    meta = [{"label": "Total beginner"} if o == q.options[0] else {} for o in q.options]
    renamed = ["Total beginner", *q.options[1:]]  # the app sends the value, but a stray rename is ignored too
    library.save_builder(form, [{**library.question_dict(x), **({"options": renamed, "settings": {"opts": meta}} if x.id == q.id else {})}
                                for x in form.questions.filter(is_removed=False)])
    library.save_builder(form, [{**library.question_dict(x), **({"options": list(q.options), "settings": {"opts": meta}} if x.id == q.id else {})}
                                for x in form.questions.filter(is_removed=False)])
    library.publish(form)
    saved = Question.objects.get(id=q.id)
    assert saved.options == q.options  # values never change
    assert saved.settings["opts"][0]["label"] == "Total beginner"
    field = next(f for f in onboarding.setup_fields(onboarding.form_questions()[0]) if f["key"] == "experience")
    first = field["options"][0]
    assert first["label"] == "Total beginner" and first["value"]


def test_a_daily_check_in_never_gets_photo_or_measurements(admin):
    """Probid 22 Dec type test: the daily page leaves photos and body measurements out, so the builder, the
    per-client editor and a type change to daily all refuse them (they belong to the weekly check-in)."""
    f = Form.objects.create(name="My daily", type="daily")
    r = admin.put(f"/api/v1/forms/{f.id}/questions/",
                  {"questions": [{"text": "Front photo", "type": "photo", "options": ["Front"]}]}, format="json")
    assert r.status_code == 400 and "daily check-in can't ask Photo upload" in r.content.decode()
    ok = admin.put(f"/api/v1/forms/{f.id}/questions/", {"questions": [{"text": "Sleep", "type": "short"}]}, format="json")
    assert ok.status_code == 200, ok.content

    s = Form.objects.create(name="Survey", type="survey")
    Question.objects.create(form=s, text="Waist", type="measures", options=["waist"])
    r = admin.patch(f"/api/v1/forms/{s.id}/", {"type": "daily"}, format="json")
    assert r.status_code == 400 and "Body measurements" in r.content.decode()


def test_body_measurements_answer_reads_in_words():
    """PC test 23 Dec: the coach saw {'waist': 78.0}; now "Waist 78 cm · Body fat 21.5%"."""
    from apps.checkins.models import measures_text

    assert measures_text({"waist": 78.0, "body_fat": 21.5}) == "Waist 78 cm · Body fat 21.5%"
