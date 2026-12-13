"""D-120 (Probid 13 Dec 2026): the Activity log reads in words. Branding shows the colour / theme before and after,
a client's preferences show each field old → new, a finished workout shows sets / time / volume, every detail sheet
has one plain sentence instead of When / By / From tiles, and the log page is paged by number."""
import pytest
from django.contrib.auth import get_user_model

from apps.activity.models import ActivityEvent
from apps.gym.models import GymSettings

pytestmark = pytest.mark.django_db


def test_branding_apply_logs_before_and_after(admin, django_capture_on_commit_callbacks):
    g = GymSettings.load()
    g.accent_color, g.theme = "#2563EB", "light"
    g.save()
    admin.patch("/api/v1/settings/branding/", {"accent_color": "#16A34A", "theme": "dark"}, format="json")
    with django_capture_on_commit_callbacks(execute=True):
        assert admin.post("/api/v1/settings/branding/apply/").status_code == 200
    e = ActivityEvent.objects.filter(verb="applied new branding").latest("created_at")
    assert e.meta["changes"] == ["Brand colour: Blue (#2563EB) → Green (#16A34A)", "Default theme: Light → Dark"]
    row = admin.get("/api/v1/activity/", {"range": "today", "page": 1}).json()["results"][0]
    assert row["line"].startswith("Brand colour: Blue (#2563EB) → Green (#16A34A)")
    d = admin.get(f"/api/v1/activity/{e.id}/").json()
    assert d["sections"][0]["title"] == "What changed" and d["sections"][0]["sub"] == ""
    assert d["summary"].endswith(".") and "applied new branding on " in d["summary"] and not d["stats"]


def test_client_preferences_show_each_field(client_user, admin, django_capture_on_commit_callbacks):
    with django_capture_on_commit_callbacks(execute=True):
        assert client_user.patch("/api/v1/auth/me/", {"unit_weight": "lb"}, format="json").status_code == 200
    e = ActivityEvent.objects.filter(verb="changed their preferences").latest("created_at")
    row = admin.get("/api/v1/activity/", {"range": "today", "page": 1}).json()["results"][0]
    assert row["id"] == str(e.id) and row["line"].startswith("Weight: ")
    d = admin.get(f"/api/v1/activity/{e.id}/").json()
    assert d["sections"][0]["title"] == "What changed" and d["sections"][0]["rows"][0]["label"] == "Weight"


def test_workout_row_line_has_sets_time_volume():
    from apps.activity.detail import row_line

    riya = get_user_model().objects.get(email="riya@example.com")
    e = ActivityEvent(actor_label=riya.full_name, kind="workout", verb="finished a workout", target_label="Push day",
                      client=riya, meta={"sets_done": 18, "sets_planned": 18, "seconds": 3120, "volume_kg": 3240})
    assert row_line(e) == "Push day · 18 of 18 sets · 52 min · 3,240 kg"


def test_log_page_is_numbered(admin):
    r = admin.get("/api/v1/activity/", {"range": "all", "page": 1, "page_size": 5}).json()
    assert "count" in r and len(r["results"]) <= 5 and r["count"] >= len(r["results"])
    # other feeds keep the cursor
    assert "count" not in admin.get("/api/v1/activity/", {"range": "all", "page_size": 5}).json()
