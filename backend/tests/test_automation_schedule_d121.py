"""D-121 (Probid 14 Dec 2026): a one-time automation for 2:10 pm did not send. A time moved on the same day must send
again, and a late poll (worker restart, deploy) inside the hour still sends, once."""
import datetime as dt

import pytest
from django.contrib.auth import get_user_model
from django.utils import timezone

from apps.automations import engine
from apps.automations.models import Automation, AutomationRun
from apps.notifications.models import Notification

pytestmark = pytest.mark.django_db
URL = "/api/v1/automations/"


def _at(h, m):
    return timezone.make_aware(dt.datetime(2026, 12, 14, h, m))


def _once(admin, riya, hhmm):
    b = {"name": "Hello test", "simple": True, "trigger": "on_date", "trigger_config": {"date": "2026-12-14", "time": hhmm},
         "title": "Hello", "body": "Hello", "channels": ["push", "in_app"], "audience": "pick",
         "audience_clients": [str(riya.id)]}
    a = admin.post(URL, b, format="json").json()
    assert admin.post(f"{URL}{a['id']}/turn-on/").status_code == 200
    return Automation.objects.get(id=a["id"])


def test_once_sends_at_its_minute_and_again_after_the_time_moves(admin, django_capture_on_commit_callbacks):
    riya = get_user_model().objects.get(email="riya@example.com")
    a = _once(admin, riya, "14:09")
    with django_capture_on_commit_callbacks(execute=True):
        assert engine.poll_triggers(_at(14, 10)) == 1
        assert engine.poll_triggers(_at(14, 15)) == 0  # once
    # moved to 14:20 the same day (the video): it goes again at 14:20
    admin.patch(f"{URL}{a.id}/", {"trigger_config": {"date": "2026-12-14", "time": "14:20"}}, format="json")
    admin.post(f"{URL}{a.id}/turn-on/")
    with django_capture_on_commit_callbacks(execute=True):
        assert engine.poll_triggers(_at(14, 15)) == 0  # not before its time
        assert engine.poll_triggers(_at(14, 20)) == 1
    assert Notification.objects.filter(recipient=riya, title="Hello").count() == 2
    assert AutomationRun.objects.filter(automation=a, status="finished").count() == 2


def test_a_missed_poll_still_sends_within_the_hour(admin, django_capture_on_commit_callbacks):
    riya = get_user_model().objects.get(email="riya@example.com")
    _once(admin, riya, "14:10")
    with django_capture_on_commit_callbacks(execute=True):
        assert engine.poll_triggers(_at(14, 35)) == 1  # the 14:10 poll never ran
        assert engine.poll_triggers(_at(14, 40)) == 0
    a2 = _once(admin, riya, "12:00")
    assert engine.poll_triggers(_at(14, 40)) == 0 and not AutomationRun.objects.filter(automation=a2).exists()  # too late


def test_poll_runs_every_minute_so_543_sends_at_543(admin, settings, django_capture_on_commit_callbacks):
    """Probid 14 Dec 2026: a 5:43 pm message came at 5:45 (poll was every 5 minutes)."""
    assert str(settings.CELERY_BEAT_SCHEDULE["automations-poll"]["schedule"]._orig_minute) == "*"
    riya = get_user_model().objects.get(email="riya@example.com")
    _once(admin, riya, "17:43")
    with django_capture_on_commit_callbacks(execute=True):
        assert engine.poll_triggers(_at(17, 42)) == 0
        assert engine.poll_triggers(_at(17, 43)) == 1
        assert engine.poll_triggers(_at(17, 44)) == 0  # once
