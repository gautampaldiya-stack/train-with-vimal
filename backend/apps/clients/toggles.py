"""Client profile toggles (tracker M72, Probid 30 Nov): Daily check-in, Weekly check-in and Water.

The coach turns them on or off per client in the client profile. A new client starts with both check-ins off
(Probid 11 Dec 2026, set in `clients.services.create_client`), and with no water card. Clients from before that can
still have None = follow the plan: on once the client has a workout or meal plan, off before that (K68). On or
follow-the-plan, a check-in goes only while a plan runs: it stops when the package ends (Probid 19 Dec 2026). Water is the
water habit: on assigns the gym's water habit, off ends it.
"""
from django.utils import timezone


def has_plan(client):
    from apps.nutrition.models import MealPlanAssignment
    from apps.training.models import AssignmentStatus, ProgramAssignment

    return (ProgramAssignment.objects.filter(client=client, status=AssignmentStatus.ACTIVE).exists()
            or MealPlanAssignment.objects.filter(client=client, status="active").exists())


def _on(client, field):
    """A check-in goes to the client only while a plan runs (Probid 19 Dec 2026: when the package ends, stops or
    expires, check-ins stop too, also when the coach had turned them on). Off = never; on / follow the plan = while
    a workout or meal plan is active."""
    cp = getattr(client, "client_profile", None)
    v = getattr(cp, field, None) if cp else None
    return v is not False and has_plan(client)


def plan_starts_on(client):
    """The day the next plan starts when none runs now (the next package, else an up-next workout or meal plan)."""
    from apps.nutrition.models import MealPlanAssignment
    from apps.packages.services import next_package
    from apps.training.models import AssignmentStatus, ProgramAssignment

    today = timezone.localdate()
    p = next_package(client, today)
    days = [p.start_date] if p else []
    days += list(ProgramAssignment.objects.filter(client=client, status=AssignmentStatus.UP_NEXT, start_date__gt=today)
                 .values_list("start_date", flat=True)[:1])
    days += list(MealPlanAssignment.objects.filter(client=client, status="up_next", start_date__gt=today)
                 .values_list("start_date", flat=True)[:1])
    return min(days) if days else None


def daily_on(client):
    return _on(client, "daily_checkin")


def weekly_on(client):
    return _on(client, "weekly_checkin")


def water_on(client):
    from apps.nutrition.services import water_habit

    return water_habit(client, timezone.localdate()) is not None


def water_ml(client):
    """The client's daily water target in ml, as their water card shows it (nutrition.services.water_goal)."""
    from apps.nutrition.models import MealPlanAssignment
    from apps.nutrition.services import water_goal, water_habit

    mp = MealPlanAssignment.objects.filter(client=client, status="active").select_related("plan", "custom_plan").first()
    return water_goal(water_habit(client, timezone.localdate()), (mp.custom_plan or mp.plan) if mp else None)


def _shown(client, v):
    return has_plan(client) if v is None else bool(v)


def state(client):
    """For the client profile: each toggle's value and whether the coach set it or it follows the plan."""
    cp = client.client_profile
    return {
        "water_ml": water_ml(client),
        # the switch: the coach's pick (on stays on between packages and waits for the next plan)
        "daily_checkin": _shown(client, cp.daily_checkin), "daily_checkin_auto": cp.daily_checkin is None,
        "weekly_checkin": _shown(client, cp.weekly_checkin), "weekly_checkin_auto": cp.weekly_checkin is None,
        "water": water_on(client), "has_plan": has_plan(client),
        # no plan runs: the check-ins wait for this day (the next package / plan start), null = nothing assigned
        "starts_on": None if has_plan(client) else plan_starts_on(client),
        # the coach's own pick: true / false, null = follow the plan
        "daily_checkin_set": cp.daily_checkin, "weekly_checkin_set": cp.weekly_checkin,
    }


def set_water(client, on, by=None):
    """On: give the client the gym's water habit (the library's water habit, else a new "Drink water" one).
    Off: end every active water habit of the client."""
    from apps.habits.models import Habit, HabitAssignment

    today = timezone.localdate()
    live = HabitAssignment.objects.filter(client=client, active=True, habit__icon="water")
    if not on:
        live.update(active=False)
        return
    if live.filter(start_date__lte=today).exists():
        return
    old = HabitAssignment.objects.filter(client=client, habit__icon="water").select_related("habit").order_by("-updated_at").first()
    if old is not None:  # her own water habit (and her own target) comes back
        old.active = True
        old.start_date = min(old.start_date, today)
        old.save(update_fields=["active", "start_date", "updated_at"])
        return
    habit = (Habit.objects.filter(icon="water").order_by("created_at").first()
             or Habit.objects.create(name="Drink water", kind=Habit.Kind.COUNTER, target=12, unit="glasses", icon="water"))
    HabitAssignment.objects.create(habit=habit, client=client, start_date=today, active=True, assigned_by=by)


def set_water_ml(client, ml, by=None):
    """Tracker 79: the coach sets the client's daily water target on the client profile. It is the client's own
    target on their water habit (in the habit's unit: ml, or glasses of 250 ml), so the water card, the reminder and
    Habits all show it. Turns the water card on when it was off."""
    from apps.habits.models import HabitAssignment

    set_water(client, True, by=by)
    a = (HabitAssignment.objects.filter(client=client, active=True, habit__icon="water").select_related("habit")
         .order_by("-updated_at").first())
    if a is None:
        return
    a.target = ml if a.habit.unit.strip().lower() == "ml" else max(1, round(ml / 250))
    a.save(update_fields=["target", "updated_at"])
