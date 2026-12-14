"""Live log 14 Dec 2026: workout_reminders crashed with "combine() argument 2 must be datetime.time, not str" for a
client who never saved Reminders (unsaved ReminderPreference keeps the model default "07:00" as a string)."""
from datetime import time

from apps.accounts.models import User
from apps.notifications import reminders
from apps.notifications.models import ReminderPreference


def test_clock_reads_strings_and_times():
    assert reminders._clock("07:00") == time(7, 0)
    assert reminders._clock(time(18, 30)) == time(18, 30)
    assert reminders._clock("bad") == time(7, 0)


def test_workout_reminders_runs_for_clients_without_saved_prefs(db):
    ReminderPreference.objects.filter(user__role="client").delete()
    assert User.objects.filter(role="client", status="active").exists()
    assert reminders.workout_reminders() >= 0
