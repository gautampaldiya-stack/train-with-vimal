"""M72 (Probid 30 Nov): client profile toggles Daily check-in, Weekly check-in and Water. Left alone they follow
the plan, so a new client with no plan sees no check-in cards and no water card (K68); the coach can turn each on or
off, and null goes back to following the plan."""
import pytest
from django.utils import timezone

from apps.activity.dashboard import checkin_today
from apps.checkins.client_page import client_daily_form, client_weekly_form
from apps.clients import toggles
from apps.habits.models import HabitAssignment
from apps.nutrition.services import water_habit

from .test_onboarding import new_client


def fresh(u):
    """A PATCH saves the profile on another object, so read the client again."""
    from django.contrib.auth import get_user_model

    return get_user_model().objects.get(id=u.id)

pytestmark = pytest.mark.django_db


def test_no_plan_no_check_in_cards(admin):
    u = new_client("toggle.new@example.com")
    u.client_profile.onboarding_done = ["account", "goal", "about", "training", "health", "food", "meals",
                                        "supplements", "body", "agree"]
    u.client_profile.save()
    assert not toggles.has_plan(u)
    assert client_daily_form(u) is None and client_weekly_form(u) is None
    assert checkin_today(u, timezone.localdate()) is None or checkin_today(u, timezone.localdate())["form"] is None
    # the coach turns them on before any plan: they wait for the plan (Probid 19 Dec 2026: check-ins only while a
    # plan runs, they stop when the package ends)
    r = admin.patch(f"/api/v1/clients/{u.id}/", {"daily_checkin": True, "weekly_checkin": True}, format="json")
    assert r.status_code == 200, r.content
    assert r.json()["toggles"]["daily_checkin"] is True and r.json()["toggles"]["daily_checkin_auto"] is False
    u = fresh(u)
    assert client_daily_form(u) is None and client_weekly_form(u) is None


def test_a_client_with_a_plan_can_be_switched_off_and_back_to_auto(admin):
    from django.contrib.auth import get_user_model

    riya = get_user_model().objects.get(email="riya@example.com")
    assert toggles.has_plan(riya) and client_daily_form(riya) is not None
    admin.patch(f"/api/v1/clients/{riya.id}/", {"daily_checkin": False, "weekly_checkin": False}, format="json")
    riya = fresh(riya)
    assert client_daily_form(riya) is None and client_weekly_form(riya) is None
    page = admin.get(f"/api/v1/clients/{riya.id}/").json()["toggles"]
    assert page["daily_checkin"] is False and page["weekly_checkin"] is False
    admin.patch(f"/api/v1/clients/{riya.id}/", {"daily_checkin": None, "weekly_checkin": None}, format="json")
    riya = fresh(riya)
    assert client_daily_form(riya) is not None and client_weekly_form(riya) is not None


def test_water_toggle_gives_and_ends_the_water_habit(admin):
    u = new_client("toggle.water@example.com")
    today = timezone.localdate()
    assert water_habit(u, today) is None
    assert admin.patch(f"/api/v1/clients/{u.id}/", {"water": True}, format="json").json()["toggles"]["water"] is True
    assert water_habit(u, today) is not None
    admin.patch(f"/api/v1/clients/{u.id}/", {"water": False}, format="json")
    assert water_habit(u, today) is None
    admin.patch(f"/api/v1/clients/{u.id}/", {"water": True}, format="json")  # the same habit comes back
    assert HabitAssignment.objects.filter(client=u, habit__icon="water").count() == 1


def test_a_new_client_starts_with_the_check_ins_off(admin):
    """Probid 11 Dec 2026: "What <client> sees" is off by default; a plan does not turn the check-ins on."""
    from apps.clients.services import create_client
    from apps.accounts.models import User
    from apps.training.models import Program, ProgramAssignment

    u = create_client(actor=User.objects.get(email="vimal@trainwithvimal.com"), full_name="Tara Default",
                      email="tara.default@example.com", send_login_link=False)[0]
    cp = u.client_profile
    assert cp.daily_checkin is False and cp.weekly_checkin is False
    ProgramAssignment.objects.create(client=u, program=Program.objects.filter(is_master=True).first(), status="active")
    u = fresh(u)
    assert toggles.has_plan(u) and not toggles.daily_on(u) and not toggles.weekly_on(u)
    assert client_daily_form(u) is None and client_weekly_form(u) is None and water_habit(u, timezone.localdate()) is None
    page = admin.get(f"/api/v1/clients/{u.id}/").json()["toggles"]
    assert page["daily_checkin"] is False and page["daily_checkin_auto"] is False and page["water"] is False
    # the coach turns one on
    admin.patch(f"/api/v1/clients/{u.id}/", {"daily_checkin": True}, format="json")
    u = fresh(u)
    assert client_daily_form(u) is not None and client_weekly_form(u) is None
