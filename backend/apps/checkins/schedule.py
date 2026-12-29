"""When a client's weekly check-in is due, and when it can be filled (Probid 2026-11-03 E23/E28, rule changed 29 Dec).

- The day comes from the client's weekly schedule: an active "Every week" FormSchedule of a weekly form (Client
  profile → Send a form → When). With none, the day the admin set in Settings → Weekly check-in (default Sunday).
- It can be filled only from that day (from the admin's "opens at" time, default 12:00 am) for the admin's number of
  days (default 2: Sunday and Monday, Probid 29 Dec: "Monday us hafte ka last day"). Early filling is closed again
  (it was "any time" from 30 Nov). After the last day the next one shows, locked until its own day. One not sent by
  then is Missed.
- Reminders at 10 am, 2 pm and 7 pm on each open day.
- A weekly check-in is stored on its due date, so the week it belongs to never depends on the day it was sent.
- Weight and body measurements are due with it (E29): same day.
"""
from datetime import datetime, time, timedelta

from django.utils import timezone

DEFAULT_WEEKDAY = 6  # Sunday
DEFAULT_TIME = time(18, 0)  # the "due" time shown with the day (a client's own schedule can set another)
DEFAULT_OPEN_TIME = time(0, 0)
DEFAULT_OPEN_DAYS = 2  # the due day and the day after
REMIND_HOURS = (10, 14, 19)
DAY_NAMES = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]


def rules():
    """(weekday, opens_at time, days open) from Settings → Weekly check-in."""
    from apps.gym.models import GymSettings

    g = GymSettings.load()
    return g.weekly_weekday, g.weekly_open_time, g.weekly_open_days


def after_days():
    """How many days after the due day it stays open (1 = due day + the next day)."""
    return max(1, rules()[2]) - 1


def slot(client):
    """(weekday 0 = Monday … 6 = Sunday, time) of this client's weekly check-in."""
    from .models import FormSchedule

    s = (FormSchedule.objects.filter(client=client, form__type="weekly", repeat=FormSchedule.Repeat.WEEK, active=True)
         .order_by("-created_at").only("weekday", "time").first()) if client is not None else None
    if s is None:
        return rules()[0], DEFAULT_TIME
    t = s.time if isinstance(s.time, time) else time.fromisoformat(str(s.time))
    return s.weekday, t


def due_on_or_after(client, day, weekday=None):
    wd = slot(client)[0] if weekday is None else weekday
    return day + timedelta(days=(wd - day.weekday()) % 7)


def due_at(client, due, t=None):
    return timezone.make_aware(datetime.combine(due, t or slot(client)[1]))


def due_for(client, day, weekday=None):
    """The due date a check-in sent on `day` belongs to: the one whose open window holds `day`, else the next one
    (older app builds sent it early)."""
    return due_on_or_after(client, day - timedelta(days=after_days()), weekday)


def window_text(weekday, days, opens=DEFAULT_OPEN_TIME):
    """"Sunday or Monday" / "Sunday to Tuesday" / "Sunday" — the days it can be filled, for the client and coach."""
    names = [DAY_NAMES[(weekday + i) % 7] for i in range(max(1, days))]
    first = names[0] if opens == time(0, 0) else f"{names[0]} from {clock(opens)}"
    if len(names) == 1:
        return first
    return f"{first} or {names[1]}" if len(names) == 2 else f"{first} to {names[-1]}"


def clock(t):
    return t.strftime("%I:%M %p").lstrip("0").lower()


def current(client, today=None, now=None):
    """{due, due_at, opens_at, closes, open, late, started, …}: the check-in to show now. The one whose window holds
    today (late once its due day passed; a sent one stays as Sent), else the next one, locked until it opens."""
    now = now or timezone.now()
    today = today or timezone.localtime(now).date()
    wd, t = slot(client)
    _wd, opens, days = rules()
    after = max(1, days) - 1
    due = due_on_or_after(client, today - timedelta(days=after), wd)
    opens_at = timezone.make_aware(datetime.combine(due, opens))
    if today == timezone.localtime(now).date():
        is_open = now >= opens_at
    else:
        is_open = today > due or (today == due and opens == time(0, 0))
    from apps.common.utils import dfmt

    # Words in the business's time zone, so a phone or browser set to another zone shows the same day (29 Dec).
    label = dfmt(due, "%a, %-d %b") + ("" if opens == time(0, 0) else f", {clock(opens)}")
    return {"due": due, "due_at": due_at(client, due, t), "opens_at": opens_at, "closes": due + timedelta(days=after),
            "open": is_open, "late": today > due, "started": is_open, "weekday": wd, "time": t,
            "window": window_text(wd, days, opens), "opens_label": label, "opens_day": DAY_NAMES[due.weekday()][:3]}


def label(client):
    """"every Sunday, 6:00 pm" for the coach's pages."""
    wd, t = slot(client)
    return f"every {DAY_NAMES[wd]}, {clock(t)}"
