"""Packages (tracker N, D-97): assign, schedule, end, the daily roll, alerts, and making packages from the plans
clients already had. One package runs at a time per client; the next one waits as Draft and can be Scheduled in
the last 15 days of the running one, starting the day after it ends."""
from datetime import timedelta

from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.activity.services import log as activity_log
from apps.common.utils import dfmt
from apps.notifications.services import notify

from .models import ALERT_DAYS, AT_RISK_DAYS, ENDING_SOON_DAYS, ClientPackage

MAX_AHEAD_DAYS = 92


def _bad(msg, field=None):
    raise ValidationError({field: [msg]} if field else [msg])


def current_package(client, today=None):
    """The package running today (Active / Ending soon), or None."""
    today = today or timezone.localdate()
    return (ClientPackage.objects.filter(client=client, state=ClientPackage.State.ON, start_date__lte=today,
                                         end_date__gte=today).order_by("-start_date").first())


def next_package(client, today=None):
    """The package that starts later (Scheduled), or None."""
    today = today or timezone.localdate()
    return (ClientPackage.objects.filter(client=client, state=ClientPackage.State.ON, start_date__gt=today)
            .order_by("start_date").first())


def _sync_profile(client):
    """Keep the client profile's package name / end date (message templates use {{package_name}})."""
    cp = getattr(client, "client_profile", None)
    if cp is None:
        return
    p = current_package(client) or next_package(client)
    name, ends = (p.name, p.end_date) if p else ("", None)
    if cp.package_name != name or cp.package_ends_on != ends:
        cp.package_name, cp.package_ends_on = name, ends
        cp.save(update_fields=["package_name", "package_ends_on"])


# ---------------------------------------------------------------- start the package's plans for one client
def _start_plans(cpk, *, actor):
    """Give the client the package's plans from its start date (workout, meal, supplements, habits)."""
    from apps.habits.models import Habit, HabitAssignment, SupplementAssignment
    from apps.nutrition.services import assign_plan_to_client
    from apps.training.models import ProgramWeek
    from apps.training.services import assign_program, customise_for_client

    client, start, today = cpk.client, cpk.start_date, timezone.localdate()
    prog = cpk.program
    if prog is not None and prog.deleted_at is None and prog.archived_at is None:
        a = assign_program(client, prog, actor=actor, start_date=start, notify_client=False)
        a.end_date = cpk.end_date
        a.save(update_fields=["end_date", "updated_at"])
        # Probid 1 Dec: a 12-week package on an 8-week plan gives the client 12 weeks; the extra weeks are empty for
        # the coach to fill (client profile → Package → Workout → Edit for X)
        if cpk.weeks > prog.weeks:
            copy = customise_for_client(a, actor=actor)
            have = set(copy.program_weeks.values_list("number", flat=True))
            ProgramWeek.objects.bulk_create([ProgramWeek(program=copy, number=n)
                                             for n in range(1, cpk.weeks + 1) if n not in have])
            copy.weeks = cpk.weeks
            copy.save(update_fields=["weeks", "updated_at"])
        cpk.program_assignment = a
    if cpk.meal_plan is not None and cpk.meal_plan.deleted_at is None:
        cpk.meal_assignment = assign_plan_to_client(client, cpk.meal_plan, actor=actor,
                                                    start_date=start if start > today else None, notify_client=False)
    sp = cpk.supplement_plan
    if sp is not None and sp.deleted_at is None:
        sa, made = SupplementAssignment.objects.get_or_create(
            plan=sp, client=client, defaults={"assigned_by": actor, "start_date": start})
        if not made:
            sa.active, sa.start_date, sa.assigned_by = True, start if not sa.active else min(sa.start_date, start), actor
            sa.save(update_fields=["active", "start_date", "assigned_by", "updated_at"])
        cpk.supplement_assignment = sa
    ids = []
    for h in Habit.objects.filter(id__in=cpk.habit_ids or []):
        ha, made = HabitAssignment.objects.get_or_create(habit=h, client=client,
                                                         defaults={"assigned_by": actor, "start_date": start})
        if not made and not ha.active:
            ha.active, ha.start_date, ha.assigned_by = True, start, actor
            ha.save(update_fields=["active", "start_date", "assigned_by", "updated_at"])
        ids.append(str(h.id))
    cpk.habit_ids = ids
    cpk.save()
    if start <= today:
        _on_start_day(cpk)


def _on_start_day(cpk):
    """The package's first day: its habits and supplements replace the ones the client had (package habits
    override the defaults), the package before it is completed."""
    from apps.habits.models import HabitAssignment, SupplementAssignment

    today = timezone.localdate()
    client = cpk.client
    if cpk.habit_ids:
        HabitAssignment.objects.filter(client=client, active=True).exclude(habit_id__in=cpk.habit_ids) \
            .update(active=False, updated_at=timezone.now())
    if cpk.supplement_assignment_id:
        SupplementAssignment.objects.filter(client=client, active=True) \
            .exclude(id=cpk.supplement_assignment_id).update(active=False, updated_at=timezone.now())
    for old in ClientPackage.objects.filter(client=client, state=ClientPackage.State.ON, start_date__lt=cpk.start_date) \
            .exclude(id=cpk.id):
        old.state, old.ended_reason = ClientPackage.State.ENDED, "completed" if old.end_date < today else "replaced"
        if old.end_date >= today:
            old.end_date = today - timedelta(days=1) if today > old.start_date else old.start_date
        old.save(update_fields=["state", "ended_reason", "end_date", "updated_at"])
    cpk.started = True
    cpk.save(update_fields=["started", "updated_at"])
    _sync_profile(client)


def _end_plans(cpk, *, today):
    """Stop what this package gave the client (on its end, or when it is ended early / removed)."""
    from apps.habits.models import HabitAssignment, SupplementAssignment
    from apps.training.models import AssignmentStatus
    pa = cpk.program_assignment
    if pa is not None and pa.status != AssignmentStatus.ENDED:
        if pa.start_date > today:  # never ran: it goes, with its own copy
            custom = pa.custom_program
            pa.delete()
            if custom is not None:
                custom.soft_delete()
        else:
            pa.status, pa.end_date, pa.end_reason = AssignmentStatus.ENDED, min(pa.end_date or today, today), "ended"
            pa.save(update_fields=["status", "end_date", "end_reason", "updated_at"])
    ma = cpk.meal_assignment
    if ma is not None and ma.status != "ended":
        if ma.start_date > today:
            ma.delete()
        else:
            ma.status, ma.end_date, ma.end_reason = "ended", today, "ended"
            ma.save(update_fields=["status", "end_date", "end_reason", "updated_at"])
    sa = cpk.supplement_assignment
    if sa is not None and sa.active:
        if sa.start_date > today:
            sa.delete()
        else:
            sa.active = False
            sa.save(update_fields=["active", "updated_at"])
    if cpk.habit_ids:
        qs = HabitAssignment.objects.filter(client=cpk.client, habit_id__in=cpk.habit_ids, active=True)
        qs.filter(start_date__gt=today).delete()
        qs.update(active=False, updated_at=timezone.now())


# ---------------------------------------------------------------- staff actions
def _dates(client, start, weeks, *, draft, exclude=None):
    """Where a new package can start. With a package running: the day after it ends, and only in its last 15 days
    (else it stays a Draft). With none: from today up to 3 months ahead."""
    today = timezone.localdate()
    cur = current_package(client, today)
    nxt = next_package(client, today)
    if exclude is not None:
        cur = None if cur is not None and cur.id == exclude.id else cur
        nxt = None if nxt is not None and nxt.id == exclude.id else nxt
    if cur is not None or nxt is not None:
        last = max([p for p in (cur, nxt) if p], key=lambda p: p.end_date)
        start = last.end_date + timedelta(days=1)
        if not draft:
            if nxt is not None:
                _bad(f"{nxt.name} is already scheduled after this one. Remove it first.")
            if cur.days_left(today) > ENDING_SOON_DAYS:
                _bad(f"{cur.name} runs until {cur.end_date:%d %b}. Keep this one as a Draft; you can schedule it "
                     f"in the last {ENDING_SOON_DAYS} days.")
    else:
        start = start or today
        if start < today or start > today + timedelta(days=MAX_AHEAD_DAYS):
            _bad("Pick a start date from today up to 3 months ahead.", "start_date")
    return start, ClientPackage.end_for(start, weeks)


BUNDLE = ("program", "meal_plan", "supplement_plan", "habit_ids")
RECORD = ("name", "price", "service_type", "amount_paid", "paid_on", "note")


@transaction.atomic
def assign(client, *, actor, name, weeks, start_date=None, draft=False, notify_client=True, **fields):
    """The package builder in the client profile: Assign (Scheduled / Active) or Save as draft."""
    start, end = _dates(client, start_date, weeks, draft=draft)
    cpk = ClientPackage.objects.create(
        client=client, name=name, weeks=weeks, start_date=start, end_date=end,
        state=ClientPackage.State.DRAFT if draft else ClientPackage.State.ON, notify=notify_client, assigned_by=actor,
        **{k: v for k, v in fields.items() if k in BUNDLE + RECORD})
    if not draft:
        _go(cpk, actor=actor)
    else:
        activity_log("saved a draft package", "plan", actor=actor, target=client, target_label=name, client=client)
    return cpk


@transaction.atomic
def update(cpk, *, actor, **fields):
    """A draft changes as a whole (plans, weeks, start); a scheduled or running one only its record (name, price,
    service type, amount paid, payment date, note) — its plans change in the Workout / Meal plan / … tabs."""
    draft = cpk.state == ClientPackage.State.DRAFT
    keys = [k for k in fields if k in RECORD or (draft and k in BUNDLE + ("weeks", "start_date", "notify"))]
    for k in keys:
        setattr(cpk, k, fields[k])
    if draft and ("weeks" in keys or "start_date" in keys):
        start, end = _dates(cpk.client, cpk.start_date, cpk.weeks, draft=True, exclude=cpk)
        cpk.start_date, cpk.end_date = start, end
        keys += ["start_date", "end_date"]
    if keys:
        cpk.save(update_fields=[*set(keys), "updated_at"])
        activity_log("edited a package", "plan", actor=actor, target=cpk.client, target_label=cpk.name,
                     client=cpk.client)
        _sync_profile(cpk.client)
    return cpk


def _go(cpk, *, actor):
    """Draft → Scheduled / Active: the plans are set up for the start date and the client hears about it."""
    today = timezone.localdate()
    _start_plans(cpk, actor=actor)
    when = "today" if cpk.start_date <= today else f"on {dfmt(cpk.start_date, '%-d %b')}"
    activity_log("assigned a package", "plan", actor=actor, target=cpk.client,
                 target_label=f"{cpk.name} · starts {when}", client=cpk.client)
    if cpk.notify:
        notify(cpk.client, "plan_assigned",
               f"Your plan starts {when}" if cpk.start_date > today else f"Your plan has started: {cpk.name}",
               f"{cpk.name} · {cpk.weeks} weeks, until {dfmt(cpk.end_date, '%-d %b %Y')}", actor=actor,
               data={"route": "/home"})
    _sync_profile(cpk.client)


@transaction.atomic
def schedule(cpk, *, actor):
    """Draft → Scheduled (starts the day after the running package ends)."""
    if cpk.state != ClientPackage.State.DRAFT:
        _bad("Only a draft can be scheduled.")
    start, end = _dates(cpk.client, cpk.start_date, cpk.weeks, draft=False)
    cpk.start_date, cpk.end_date, cpk.state = start, end, ClientPackage.State.ON
    cpk.save(update_fields=["start_date", "end_date", "state", "updated_at"])
    _go(cpk, actor=actor)
    return cpk


@transaction.atomic
def remove(cpk, *, actor):
    """A Draft or Scheduled package goes (nothing ran yet): its plans that were waiting are taken off."""
    today = timezone.localdate()
    if cpk.state == ClientPackage.State.ON and cpk.start_date <= today:
        _bad("This package has started. End it instead.")
    if cpk.state == ClientPackage.State.ON:
        _end_plans(cpk, today=today)
    activity_log("removed a package", "plan", actor=actor, target=cpk.client, target_label=cpk.name,
                 client=cpk.client)
    client = cpk.client
    cpk.delete()
    _sync_profile(client)


@transaction.atomic
def end_now(cpk, *, actor):
    """End a running package today: its plans stop; the next one (if scheduled) starts tomorrow as planned."""
    today = timezone.localdate()
    if cpk.state != ClientPackage.State.ON or cpk.start_date > today:
        _bad("Only a running package can be ended.")
    _end_plans(cpk, today=today)
    cpk.state, cpk.ended_reason, cpk.end_date = ClientPackage.State.ENDED, "ended", today
    cpk.save(update_fields=["state", "ended_reason", "end_date", "updated_at"])
    activity_log("ended a package", "plan", actor=actor, target=cpk.client, target_label=cpk.name, client=cpk.client)
    notify(cpk.client, "plan_ended", "Your plan has ended", f"{cpk.name} · {actor.first_name} will set what is next",
           actor=actor, data={"route": "/home"})
    _sync_profile(cpk.client)


# ---------------------------------------------------------------- daily roll + alerts
def roll(today=None):
    """Daily (after the plans roll): start-day work for packages starting today, complete the ones that ended,
    alerts to Vimal and the coach 15 / 10 / 5 days before the end. Returns (started, completed, alerts)."""
    from apps.notifications.staff import team_alert

    today = today or timezone.localdate()
    started = completed = alerts = 0
    for cpk in ClientPackage.objects.filter(state=ClientPackage.State.ON, started=False, start_date__lte=today) \
            .select_related("client"):
        _on_start_day(cpk)
        if cpk.notify:
            notify(cpk.client, "plan_assigned", f"Your plan starts today: {cpk.name}",
                   f"{cpk.weeks} weeks, until {dfmt(cpk.end_date, '%-d %b %Y')}", data={"route": "/home"})
        started += 1
    for cpk in ClientPackage.objects.filter(state=ClientPackage.State.ON, end_date__lt=today).select_related("client"):
        if not ClientPackage.objects.filter(client=cpk.client, state=ClientPackage.State.ON,
                                            start_date__gt=cpk.end_date).exists():
            _end_plans(cpk, today=today)  # nothing next: the package's plans stop with it
        cpk.state, cpk.ended_reason = ClientPackage.State.ENDED, "completed"
        cpk.save(update_fields=["state", "ended_reason", "updated_at"])
        _sync_profile(cpk.client)
        completed += 1
    for cpk in ClientPackage.objects.filter(state=ClientPackage.State.ON, start_date__lte=today,
                                            end_date__gte=today, end_date__lte=today + timedelta(days=ALERT_DAYS[0])) \
            .select_related("client", "client__client_profile"):
        left = cpk.days_left(today)
        due = [d for d in ALERT_DAYS if left <= d and d not in (cpk.alerts_sent or [])]
        if not due or next_package(cpk.client, today) is not None:
            continue
        d = min(due)
        team_alert("package_ending", cpk.client, f"{cpk.client.full_name}'s package ends in {left} days",
                   f"{cpk.name} ends on {dfmt(cpk.end_date, '%-d %b')}. Set the next package.", notify_event="package_ending",
                   data={"route": f"/clients/{cpk.client_id}?tab=plans"})
        cpk.alerts_sent = sorted(set((cpk.alerts_sent or []) + due))
        cpk.save(update_fields=["alerts_sent", "updated_at"])
        alerts += 1
    return started, completed, alerts


def at_risk_reason(client, today=None):
    """Client list / dashboard / profile: "Package ends in 8 days" from 10 days before the end, while nothing is
    scheduled after it."""
    today = today or timezone.localdate()
    cur = current_package(client, today)
    if cur is None or next_package(client, today) is not None:
        return ""
    left = cur.days_left(today)
    if left <= AT_RISK_DAYS:
        return "Package ends today" if left <= 1 else f"Package ends in {left} days"
    return ""


# ---------------------------------------------------------------- packages from the plans clients already had
def convert_existing(today=None, stdout=None):
    """Best effort (tracker N9): every active client with a running workout or meal plan and no package gets an
    Active package for those plans, from the plan's own start date. Returns (made, skipped [(client, why)])."""
    from apps.accounts.models import AccountStatus, User
    from apps.habits.models import HabitAssignment, SupplementAssignment
    from apps.nutrition.models import MealPlanAssignment
    from apps.training.models import AssignmentStatus, ProgramAssignment

    today = today or timezone.localdate()
    made, skipped = 0, []
    for client in User.objects.filter(role="client", status=AccountStatus.ACTIVE).select_related("client_profile"):
        if ClientPackage.objects.filter(client=client).exists():
            continue
        pa = (ProgramAssignment.objects.filter(client=client, status=AssignmentStatus.ACTIVE)
              .select_related("program", "custom_program").order_by("-start_date").first())
        ma = (MealPlanAssignment.objects.filter(client=client, status="active").select_related("plan")
              .order_by("-start_date").first())
        if pa is None and ma is None:
            skipped.append((client, "no workout or meal plan running"))
            continue
        cp = getattr(client, "client_profile", None)
        start = min([x.start_date for x in (pa, ma) if x is not None])
        if pa is not None and pa.end_date:
            end = pa.end_date
        elif cp is not None and cp.package_ends_on and cp.package_ends_on >= today:
            end = cp.package_ends_on
        else:
            end = start + timedelta(weeks=(pa.effective_program.weeks if pa else 12)) - timedelta(days=1)
        if end < today:
            end = today + timedelta(days=ENDING_SOON_DAYS + 13)  # ran past its weeks: keep it running 4 weeks
        weeks = max(1, min(52, ((end - start).days + 1 + 6) // 7))
        name = (cp.package_name if cp is not None and cp.package_name else
                (pa.effective_program.name if pa else ma.plan.name))
        sa = SupplementAssignment.objects.filter(client=client, active=True).order_by("-start_date").first()
        cpk = ClientPackage.objects.create(
            client=client, name=name[:80], weeks=weeks, start_date=start, end_date=end, state=ClientPackage.State.ON,
            program_assignment=pa, meal_assignment=ma, supplement_assignment=sa, started=True, converted=True,
            program=pa.program if pa else None, meal_plan=ma.plan if ma else None, supplement_plan=sa.plan if sa else None,
            habit_ids=[str(h) for h in HabitAssignment.objects.filter(client=client, active=True)
                       .values_list("habit_id", flat=True)],
            notify=False, note="Made from the plans the client already had")
        _sync_profile(client)
        made += 1
        if stdout:
            stdout.write(f"made  {client.full_name}: {cpk.name} {start} → {end}")
    if stdout:
        for c, why in skipped:
            stdout.write(f"skip  {c.full_name}: {why}")
    return made, skipped


def summary(cpk, today=None):
    today = today or timezone.localdate()
    return {"status": cpk.status(today), "days_left": max(0, cpk.days_left(today)),
            "can_schedule": cpk.state == ClientPackage.State.DRAFT and _can_schedule(cpk.client, today)}


def _can_schedule(client, today):
    cur, nxt = current_package(client, today), next_package(client, today)
    if nxt is not None:
        return False
    return cur is None or cur.days_left(today) <= ENDING_SOON_DAYS


__all__ = ["ClientPackage", "update", "assign", "schedule", "remove", "end_now", "roll", "at_risk_reason",
           "convert_existing", "current_package", "next_package", "summary"]
