"""Tracker Q3 (Probid 1 Dec): swap two days of one week (Monday to Sunday) for that week only.

Vimal, the client's coach and the client can swap. A client swaps today with a later day of this week (Train page →
⋯ → Swap day); staff can swap any two days of this week from today on, and of any later week up to
`WEEKS_AHEAD` weeks from now (Probid 11 Dec: plan next week's days too). A day is in at most one swap, a day with a
workout logged (or going) can't be swapped, and Undo works until one of the two days has a workout. The plan itself
never changes: `clients.metrics.program_day_for` looks the swap up, so the Train page, Home, the strip, adherence and
the coach views all show the swapped days. Each swap and undo is in the activity log (client profile → Activity).
"""

from datetime import timedelta

from django.db import IntegrityError, transaction
from django.db.models import Q
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.activity.services import log as activity_log
from apps.clients.metrics import active_program, program_day_for

from .models import DaySwap, WorkoutLog

DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
WEEKS_AHEAD = 8  # how far ahead staff can swap days (this week = 0)


def _bad(msg):
    raise ValidationError([msg])


def week_of(day):
    monday = day - timedelta(days=day.weekday())
    return monday, monday + timedelta(days=6)


def day_label(pd):
    if pd is None:
        return "Rest"
    if pd.is_rest and not pd.exercises.exists():
        return "Rest"
    if pd.is_rest:  # a rest day with the coach's light work (cardio, mobility)
        n = pd.exercises.count()
        return f"Rest day + {n} exercise{'s' if n != 1 else ''}"
    return pd.name or "Workout"


def _has_workout(pd):
    return pd is not None and (not pd.is_rest or pd.exercises.exists())


def week_in_reach(day):
    """True for a day of this week or of one of the next `WEEKS_AHEAD` weeks."""
    this_monday = week_of(timezone.localdate())[0]
    gap = (week_of(day)[0] - this_monday).days // 7
    return 0 <= gap <= WEEKS_AHEAD


def week_days(client, day=None):
    """One week's 7 days for the swap pickers: date, what is planned now, whether it can be swapped, its swap.
    This week when [day] is not given (or is out of reach)."""
    today = timezone.localdate()
    if day is None or not week_in_reach(day):
        day = today
    monday, sunday = week_of(day)
    swaps = {s.first: s for s in DaySwap.objects.filter(client=client, first__range=(monday, sunday))}
    swaps.update({s.second: s for s in swaps.values()})
    logged = set(WorkoutLog.objects.filter(client=client, date__range=(monday, sunday))
                 .exclude(status=WorkoutLog.Status.DISCARDED).values_list("date", flat=True))
    out = []
    for i in range(7):
        d = monday + timedelta(days=i)
        pa = active_program(client, d)
        pd = program_day_for(pa, d)
        s = swaps.get(d)
        out.append({"date": d, "weekday": DAYS[i], "name": day_label(pd), "workout": _has_workout(pd),
                    "past": d < today, "logged": d in logged,
                    "swap": {"id": s.id, "with": s.other(d), "with_weekday": DAYS[s.other(d).weekday()],
                             "by_coach": s.by_id != client.id} if s else None})
    return out


def swap(client, first, second, *, actor):
    today = timezone.localdate()
    if first == second:
        _bad("Pick two different days.")
    first, second = sorted([first, second])
    this_week = week_of(first) == week_of(today)
    if week_of(first) != week_of(second):
        _bad("Both days must be in the same week (Monday to Sunday).")
    if actor.is_client and not this_week:
        _bad("Both days must be in this week (Monday to Sunday).")
    if first < today:
        _bad("A day that has passed can't be swapped.")
    if not week_in_reach(first):
        _bad(f"Days can be swapped up to {WEEKS_AHEAD} weeks ahead.")
    if actor.is_client and first != today:
        _bad("Swap today with a later day of this week.")
    if DaySwap.objects.filter(client=client).filter(Q(first__in=[first, second]) | Q(second__in=[first, second])).exists():
        _bad("One of these days is already swapped. Undo that swap first.")
    if WorkoutLog.objects.filter(client=client, date__in=[first, second]).exclude(
            status=WorkoutLog.Status.DISCARDED).exists():
        _bad("A workout is already logged on one of these days.")
    pa1, pa2 = active_program(client, first), active_program(client, second)
    pd1, pd2 = program_day_for(pa1, first), program_day_for(pa2, second)
    if pa1 is None and pa2 is None:
        _bad("There is no plan in that week yet.")
    if not _has_workout(pd1) and not _has_workout(pd2):
        _bad("Both days are rest days, so there is nothing to swap.")
    try:
        with transaction.atomic():
            s = DaySwap.objects.create(client=client, first=first, second=second, first_name=day_label(pd1),
                                       second_name=day_label(pd2), by=actor)
    except IntegrityError:
        _bad("One of these days is already swapped. Undo that swap first.")
    line = f"{DAYS[first.weekday()]} ({s.first_name}) ↔ {DAYS[second.weekday()]} ({s.second_name})"
    activity_log("swapped workout days", "workout", actor=actor, target=client, target_label=line, client=client,
                 meta={"first": str(first), "second": str(second)})
    if not actor.is_client:
        from apps.notifications.services import tell_clients

        from apps.common.utils import dfmt

        when = "This week" if this_week else f"Week of {dfmt(week_of(first)[0], '%-d %b')}"
        tell_clients([client], "workout_plan_updated", "Your coach swapped two days",
                     f"{when}: {DAYS[first.weekday()]} is now {s.second_name}, {DAYS[second.weekday()]} is now "
                     f"{s.first_name}.", actor=actor, route="/train")
    return s


def undo(s, *, actor):
    today = timezone.localdate()
    if s.first < today:
        _bad("This swap has started, so it stays.")
    if WorkoutLog.objects.filter(client=s.client, date__in=[s.first, s.second]).exclude(
            status=WorkoutLog.Status.DISCARDED).exists():
        _bad("A workout is already logged on one of these days, so the swap stays.")
    line = f"{DAYS[s.first.weekday()]} ↔ {DAYS[s.second.weekday()]}"
    s.delete()
    activity_log("undid a day swap", "workout", actor=actor, target=s.client, target_label=line, client=s.client)
