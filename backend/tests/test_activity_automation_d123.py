"""Probid 15 Dec 2026: five "turned on an automation de" rows on the dashboard, and a drawer with one sentence.
A real switch on / off is one line; automation lines stay off the dashboard's Recent activity; the name is quoted;
the drawer shows the automation (status, when it sends, who gets it, channels, message)."""
import pytest
from django.contrib.auth import get_user_model

from apps.activity.models import ActivityEvent

pytestmark = pytest.mark.django_db
URL = "/api/v1/automations/"


def _make(admin):
    riya = get_user_model().objects.get(email="riya@example.com")
    b = {"name": "de", "simple": True, "trigger": "on_date", "trigger_config": {"date": "2026-12-14", "time": "17:43"},
         "title": "Hello", "body": "Hello {{first_name}}", "channels": ["push", "in_app"], "audience": "pick",
         "audience_clients": [str(riya.id)]}
    return admin.post(URL, b, format="json").json()["id"]


def test_one_line_per_real_switch_and_not_on_the_dashboard(admin, django_capture_on_commit_callbacks):
    aid = _make(admin)
    with django_capture_on_commit_callbacks(execute=True):
        for _ in range(3):  # "Save and keep on" turns it on again each time
            assert admin.post(f"{URL}{aid}/turn-on/").status_code == 200
        admin.post(f"{URL}{aid}/turn-off/")
        admin.post(f"{URL}{aid}/turn-off/")
    evs = ActivityEvent.objects.filter(target_type="Automation", target_id=str(aid))
    assert evs.filter(verb="turned on an automation").count() == 1
    assert evs.filter(verb="turned off an automation").count() == 1
    recent = admin.get("/api/v1/dashboard/admin/").json()["recent_activity"]
    assert not [r for r in recent if r["target_type"] == "Automation"]


def test_drawer_shows_the_automation(admin, django_capture_on_commit_callbacks):
    aid = _make(admin)
    with django_capture_on_commit_callbacks(execute=True):
        admin.post(f"{URL}{aid}/turn-on/")
    e = ActivityEvent.objects.get(target_type="Automation", target_id=str(aid), verb="turned on an automation")
    d = admin.get(f"/api/v1/activity/{e.id}/").json()
    assert "turned on an automation “de” on " in d["summary"]
    rows = {r["label"]: r for r in d["sections"][0]["rows"]}
    assert d["sections"][0]["title"] == "Automation"
    assert rows["Status now"]["value"] == "On"
    assert rows["Sends"]["value"] == "On Mon, 14 Dec 2026 at 5:43 pm"
    assert rows["Who gets it"]["value"] == "1 picked person"
    assert rows["Channels"]["value"] == "Push + In-app"
    assert rows["Title"]["value"] == "Hello" and rows["Message"]["value"] == "Hello [first name]"
    row = admin.get("/api/v1/activity/", {"range": "today", "page": 1}).json()["results"][0]
    assert row["line"] == "“de”"
