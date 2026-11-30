"""Estimated body composition (US Navy formula, Probid 30 Nov): worked out, never typed in."""
from datetime import timedelta

import pytest
from django.utils import timezone

from apps.checkins.bodycomp import DEFAULT_FORMULA, body_fat_pct, card, masses


def test_formula_men_and_women_in_inches():
    # men: 86.010·log10(waist−neck) − 70.041·log10(height) + 36.76, all in inches (cm / 2.54)
    import math
    w, n, h = 85 / 2.54, 38 / 2.54, 178 / 2.54
    want = round(86.010 * math.log10(w - n) - 70.041 * math.log10(h) + 36.76, 1)
    assert body_fat_pct("male", 178, 85, 38, coeffs=DEFAULT_FORMULA) == want
    hp = 98 / 2.54
    w2, n2, h2 = 72 / 2.54, 32 / 2.54, 163 / 2.54
    want2 = round(163.205 * math.log10(w2 + hp - n2) - 97.684 * math.log10(h2) - 78.387, 1)
    # same answer as the spec's centimetre form (−104.912 with cm)
    assert want2 == round(163.205 * math.log10(72 + 98 - 32) - 97.684 * math.log10(163) - 104.912, 1) == 28.2
    assert body_fat_pct("female", 163, 72, 32, 98, coeffs=DEFAULT_FORMULA) == want2
    # missing bits -> nothing, never a guess
    assert body_fat_pct("female", 163, 72, 32, None, coeffs=DEFAULT_FORMULA) is None
    assert body_fat_pct("", 163, 72, 32, coeffs=DEFAULT_FORMULA) is None
    assert body_fat_pct("male", None, 85, 38, coeffs=DEFAULT_FORMULA) is None
    assert body_fat_pct("male", 178, 38, 40, coeffs=DEFAULT_FORMULA) is None  # waist under neck


def test_the_gyms_example_65kg_at_15_percent():
    assert masses(65, 15) == (9.75, 55.25)


@pytest.mark.django_db
def test_formula_is_set_in_the_backend():
    from apps.checkins.bodycomp import formula
    from apps.gym.models import GymSettings

    g = GymSettings.objects.first() or GymSettings.objects.create()
    g.body_fat_formula = {"male": {"c": 30}}
    g.save()
    f = formula()
    assert f["male"] == {"a": 86.010, "b": 70.041, "c": 30.0} and f["female"] == DEFAULT_FORMULA["female"]


@pytest.mark.django_db
def test_measurements_work_out_body_fat_and_the_weekly_card(client_user):
    from apps.accounts.models import User
    from apps.checkins.models import Measurement, WeightLog

    u = User.objects.get(email="riya@example.com")
    u.gender = "male"
    u.save(update_fields=["gender"])
    cp = u.client_profile
    cp.height_cm = 178
    cp.save(update_fields=["height_cm"])
    today = timezone.localdate()
    d1, d2 = today - timedelta(days=7), today
    Measurement.objects.filter(client=u, date__gte=d1 - timedelta(days=60)).delete()
    WeightLog.objects.filter(client=u, date__gte=d1 - timedelta(days=60)).delete()
    WeightLog.objects.create(client=u, date=d1, weight_kg=80)
    WeightLog.objects.create(client=u, date=d2, weight_kg=79)
    from apps.checkins.services import save_measures

    save_measures(u, d1, {"waist": 90, "neck": 38})
    m = save_measures(u, d2, {"waist": 88, "neck": 38})
    assert m.values["body_fat"] == body_fat_pct("male", 178, 88, 38)
    # a typed body fat never sticks: it is worked out again
    m = save_measures(u, d2, {"body_fat": 40})
    assert m.values["body_fat"] == body_fat_pct("male", 178, 88, 38)
    # neck taken off -> no body fat on that day
    assert "body_fat" not in save_measures(u, d2, {"neck": None}).values
    save_measures(u, d2, {"neck": 38})

    c = card(u, today)
    bf = c["now"]["body_fat"]
    fat, lean = masses(79, bf)
    assert (c["now"]["fat_kg"], c["now"]["lean_kg"]) == (fat, lean) and round(fat + lean, 2) == 79
    assert c["previous"]["body_fat"] == body_fat_pct("male", 178, 90, 38)
    assert c["change"]["body_fat"] == round(bf - c["previous"]["body_fat"], 2)
    assert not c["missing"]


@pytest.mark.django_db
def test_card_says_what_is_missing(client_user):
    from apps.accounts.models import User
    from apps.checkins.models import Measurement

    u = User.objects.get(email="riya@example.com")
    u.gender = "female"
    u.save(update_fields=["gender"])
    Measurement.objects.filter(client=u).delete()
    c = card(u, timezone.localdate())
    assert c["now"] is None and {"waist", "neck", "hips"} <= set(c["missing"])


@pytest.mark.django_db
def test_weekly_form_gets_what_the_live_estimate_needs(client_user):
    from apps.accounts.models import User
    from apps.checkins.client_page import body_comp_input

    u = User.objects.get(email="riya@example.com")
    b = body_comp_input(u)
    assert set(b) == {"sex", "height_cm", "weight_kg", "formula", "last"}
    assert b["formula"]["male"]["a"] == 86.010
