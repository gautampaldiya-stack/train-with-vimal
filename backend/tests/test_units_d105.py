"""D-105: a client's own units (More → Units & preferences) in the words the server writes for them.

Everything is stored in kg / cm / ml; only the client's own texts change. Staff always read kg / cm / L.
"""
from decimal import Decimal

from django.utils import timezone

from apps.accounts.models import User
from apps.checkins.models import WeightLog
from apps.common import units


def _riya_units(w="lb", ln="in", water="oz"):
    User.objects.filter(email="riya@example.com").update(unit_weight=w, unit_length=ln, unit_water=water)


def test_helpers_follow_the_reader_and_staff_see_kg(db):
    riya = User.objects.get(email="riya@example.com")
    riya.unit_weight, riya.unit_length, riya.unit_water = "lb", "in", "oz"
    assert units.w(61.2) == "61.2 kg" and units.height(170) == "170 cm" and units.water(2500) == "2.5 L"
    with units.viewing(riya):
        assert units.w(61.23) == "135 lb"  # lb shows 1 decimal at most
        assert units.w(61.24, places=2) == "135 lb"
        assert units.w_fixed(61) == "134.5 lb" and units.w_delta(-0.5) == "−1.1 lb"
        assert units.length(82) == "32.3 in" and units.height(170) == "5 ft 7 in"
        assert units.water(2500) == "85 fl oz" and units.w_volume(1000) == "2,205 lb"
    # back to kg once the block ends; a coach is always kg even with lb saved on the row
    assert units.w(61.2) == "61.2 kg"
    coach = User.objects.get(email="aman@trainwithvimal.com")
    coach.unit_weight = "lb"
    with units.viewing(coach):
        assert units.w(61.2) == "61.2 kg"


def test_my_activity_shows_the_weight_in_lb_for_a_client_in_lb(client_user, db):
    _riya_units()
    client_user.post("/api/v1/me/weights/", {"date": timezone.localdate().isoformat(), "weight_kg": 61.23},
                     format="json")
    d = client_user.get("/api/v1/me/activity/").json()
    item = next(i for i in d["days"][0]["items"] if i["title"] == "Logged weight")
    assert item["rows"][0] == ["Weight", "135.0 lb"]


def test_reader_is_reset_between_requests(client_user, admin, db):
    _riya_units()
    client_user.get("/api/v1/me/activity/")
    # the next request (staff) must not inherit the client's lb
    assert units.weight_unit() == "kg"
    admin.get("/api/v1/auth/me/")
    assert units.weight_unit() == "kg"


def test_weight_typed_in_lb_keeps_two_decimals_and_reads_back(client_user, db):
    """150 lb = 68.0389 kg: saved as 68.04 so it shows 150 lb again (not 149.9)."""
    _riya_units()
    kg = round(150 / units.LB, 2)
    r = client_user.post("/api/v1/me/weights/", {"date": timezone.localdate().isoformat(), "weight_kg": kg},
                         format="json")
    assert r.status_code in (200, 201), r.content
    w = WeightLog.objects.filter(client__email="riya@example.com", date=timezone.localdate()).first()
    assert w.weight_kg == Decimal("68.04")
    riya = User.objects.get(email="riya@example.com")
    with units.viewing(riya):
        assert units.w(w.weight_kg) == "150 lb"
