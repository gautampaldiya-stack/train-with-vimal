from apps.common import units
from datetime import timedelta
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.db import transaction
from django.db.models import Max
from django.db import models
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.activity.services import log as activity_log
from apps.notifications.services import notify

from .models import (
    AssignmentStatus,
    Exercise,
    Program,
    ProgramAssignment,
    ProgramDay,
    ProgramExercise,
    ProgramWeek,
    SetLog,
    WorkoutEdit,
    WorkoutLog,
)

User = get_user_model()

EXERCISE_FIELDS = ["exercise_id", "order", "superset_group", "sets", "reps", "rpe", "rest_seconds", "tempo",
                   "target_weight_kg", "bpm_min", "bpm_max", "rest_warmup_seconds", "rest_drop_seconds", "rest_locked",
                   "set_rests", "alternatives", "note", "override", "circuit"]


def normalize_circuits(rows):
    """Tracker P: every exercise of one circuit (same key) takes the first one's name / rounds / rests, its sets =
    the rounds, and it leaves any superset. Rows are the day's exercises as sent (dicts), changed in place."""
    first = {}
    for ed in rows:
        c = ed.get("circuit") or {}
        if c.get("key"):
            first.setdefault(c["key"], c)
    for ed in rows:
        c = ed.get("circuit") or {}
        if c.get("key"):
            ed["circuit"] = dict(first[c["key"]])
            ed["sets"] = ed["circuit"]["rounds"]
            ed["superset_group"] = ""


def circuit_rounds(wl):
    """A finished or running workout's circuits, round by round (tracker P5/P6): for each circuit of its day, the
    exercises, and per round whether every exercise is ticked and how long it took. A round's time runs from the last
    tick before it (the previous round, else the last tick before the circuit, else the workout start) to its last
    tick, so the rest between rounds is part of it."""
    if not wl.program_day_id:
        return []
    pes = [e for e in ProgramExercise.objects.filter(day_id=wl.program_day_id).order_by("order")
           if (e.circuit or {}).get("key")]
    if not pes:
        return []
    sets = list(wl.sets.filter(done=True).exclude(done_at=None).order_by("done_at"))
    logged = list(wl.sets.select_related("exercise").filter(program_exercise__in=[e.id for e in pes], is_warmup=False)
                  .order_by("set_number"))
    order = {e.id: e.order for e in pes}
    out = []
    for key in dict.fromkeys(e.circuit["key"] for e in pes):
        members = [e for e in pes if e.circuit["key"] == key]
        c = members[0].circuit
        ids = {e.id for e in members}
        mine = [s for s in sets if s.program_exercise_id in ids]
        n = max([c.get("rounds", 1)] + [s.set_number for s in mine])
        first_tick = mine[0].done_at if mine else None
        before = [s.done_at for s in sets if s.program_exercise_id not in ids and first_tick and s.done_at < first_tick]
        start = before[-1] if before else wl.started_at
        rounds = []
        for r in range(1, n + 1):
            in_r = [s for s in mine if s.set_number == r]
            done = len({s.program_exercise_id for s in in_r}) >= len(members)
            end = max((s.done_at for s in in_r), default=None)
            secs = int((end - start).total_seconds()) if end and start and end >= start else None
            # the rest after the round = the rest of its last tick (planned by the coach, what the client really did)
            last = max(in_r, key=lambda s: s.done_at) if in_r and done else None
            rows = sorted([s for s in logged if s.program_exercise_id in ids and s.set_number == r],
                          key=lambda s: order.get(s.program_exercise_id, 0))
            rounds.append({
                "round": r, "done": done, "seconds": secs if done else None,
                "rest_planned": last.rest_planned if last else None, "rest_actual": last.rest_actual if last else None,
                "sets": [{"program_exercise": s.program_exercise_id, "exercise": str(s.exercise_id),
                          "exercise_name": s.exercise.name, "log_type": s.exercise.log_type,
                          "reps": s.reps, "seconds": s.seconds, "bpm": s.bpm,
                          "weight_kg": str(s.weight_kg) if s.weight_kg is not None else None,
                          "is_bodyweight": s.is_bodyweight, "done": s.done} for s in rows],
            })
            if end:
                start = end
        out.append({"key": key, "name": c.get("name", ""), "rounds_planned": c.get("rounds", 1),
                    "rest_exercises": c.get("rest_exercises", 0), "rest_rounds": c.get("rest_rounds", 0),
                    "program_exercises": [e.id for e in members], "rounds": rounds})
    return out


# ---------------------------------------------------------------- program tree
def new_program(*, name, weeks, days_per_week, goal_line="", level="any", actor=None):
    """New program modal: N weeks, the first `days_per_week` days are workout days, the rest rest days."""
    with transaction.atomic():
        p = Program.objects.create(name=name, weeks=weeks, days_per_week=days_per_week, goal_line=goal_line,
                                   level=level, created_by=actor)
        for n in range(1, weeks + 1):
            w = ProgramWeek.objects.create(program=p, number=n)
            ProgramDay.objects.bulk_create([
                ProgramDay(week=w, weekday=i, is_rest=i >= days_per_week,
                           name="" if i < days_per_week else "Rest") for i in range(7)
            ])
    return p


def copy_tree(src, dst):
    """Copy every week/day/exercise of `src` into the (empty) program `dst`."""
    for w in src.program_weeks.prefetch_related("days__exercises"):
        nw = ProgramWeek.objects.create(program=dst, number=w.number)
        for d in w.days.all():
            nd = ProgramDay.objects.create(week=nw, weekday=d.weekday, name=d.name, is_rest=d.is_rest,
                                           rest_note=d.rest_note)
            ProgramExercise.objects.bulk_create([
                ProgramExercise(day=nd, **{f: getattr(e, f) for f in EXERCISE_FIELDS}) for e in d.exercises.all()
            ])


@transaction.atomic
def duplicate_program(src, *, actor=None, name=None, as_master=True, master=None):
    dst = Program.objects.create(name=name or f"{src.name} (copy)"[:120], goal_line=src.goal_line,
                                 level=src.level, weeks=src.weeks, days_per_week=src.days_per_week,
                                 is_master=as_master, master=master, created_by=actor)
    copy_tree(src, dst)
    return dst


@transaction.atomic
def sync_structure(program, weeks_data):
    """Make the program's tree equal `weeks_data`. Rows with an id are updated in place, so workouts
    already logged against a day keep pointing at it; rows without an id are created; the rest go."""
    existing_weeks = {w.id: w for w in program.program_weeks.all()}
    keep_weeks = set()
    # Week numbers are unique: park the kept ones on high numbers first so renumbering never clashes.
    for w in program.program_weeks.all():
        w.number += 1000
        w.save(update_fields=["number"])
    for wd in weeks_data:
        w = existing_weeks.get(wd.get("id")) if wd.get("id") else None
        if w is None:
            w = ProgramWeek.objects.create(program=program, number=wd["number"])
        else:
            w.number = wd["number"]
            w.save(update_fields=["number"])
        keep_weeks.add(w.id)
        existing_days = {d.id: d for d in w.days.all()}
        for d in w.days.all():
            d.weekday += 10
            d.save(update_fields=["weekday"])
        keep_days = set()
        for dd in wd.get("days", []):
            d = existing_days.get(dd.get("id")) if dd.get("id") else None
            if d is None:
                # a day moved in from another week keeps its id
                d = ProgramDay.objects.filter(id=dd.get("id"), week__program=program).first() if dd.get("id") else None
            if d is None:
                d = ProgramDay(week=w)
            d.week = w
            d.weekday = dd["weekday"]
            d.name = dd.get("name", "")
            d.is_rest = dd.get("is_rest", False)
            d.rest_note = dd.get("rest_note", "")
            d.save()
            keep_days.add(d.id)
            existing_ex = {e.id: e for e in d.exercises.all()}
            keep_ex = set()
            normalize_circuits(dd.get("exercises", []))
            for i, ed in enumerate(dd.get("exercises", [])):
                e = existing_ex.get(ed.get("id")) if ed.get("id") else None
                if e is None:
                    e = ProgramExercise(day=d)
                e.exercise = ed["exercise"]
                e.order = i
                for f in ("superset_group", "sets", "reps", "rpe", "rest_seconds", "tempo", "target_weight_kg",
                          "bpm_min", "bpm_max", "rest_warmup_seconds", "rest_drop_seconds", "rest_locked",
                          "set_rests", "alternatives", "note", "override", "circuit"):
                    if f in ed:
                        setattr(e, f, ed[f])
                e.save()
                keep_ex.add(e.id)
            d.exercises.exclude(id__in=keep_ex).delete()
        w.days.exclude(id__in=keep_days).delete()
    program.program_weeks.exclude(id__in=keep_weeks).delete()
    n = len(weeks_data)
    week1 = next((w for w in weeks_data if w["number"] == 1), None)
    program.weeks = n
    if week1:
        program.days_per_week = sum(1 for d in week1.get("days", []) if not d.get("is_rest"))
    program.save(update_fields=["weeks", "days_per_week", "updated_at"])
    return program


@transaction.atomic
def copy_week(program, number):
    """Copy week N → N+1 (replacing it), or on the last week make a new week."""
    src = program.program_weeks.prefetch_related("days__exercises").get(number=number)
    dst = program.program_weeks.filter(number=number + 1).first()
    if dst is None:
        dst = ProgramWeek.objects.create(program=program, number=number + 1)
        program.weeks = max(program.weeks, number + 1)
        program.save(update_fields=["weeks", "updated_at"])
    else:
        dst.days.all().delete()
    for d in src.days.all():
        nd = ProgramDay.objects.create(week=dst, weekday=d.weekday, name=d.name, is_rest=d.is_rest,
                                       rest_note=d.rest_note)
        ProgramExercise.objects.bulk_create([
            ProgramExercise(day=nd, **{f: getattr(e, f) for f in EXERCISE_FIELDS}) for e in d.exercises.all()
        ])
    return dst


@transaction.atomic
def add_exercise_to_day(program, exercise, weekday):
    """Exercise page → Add to program: the exercise goes to the end of that weekday in every week where it is a
    workout day, with the exercise's default sets and reps. A day that already has it is left alone (no doubles).
    Returns how many weeks got it."""
    from django.db.models import Max

    days = ProgramDay.objects.filter(week__program=program, weekday=weekday, is_rest=False).exclude(
        exercises__exercise=exercise)
    n = 0
    for d in days:
        last = d.exercises.aggregate(m=Max("order"))["m"]
        ProgramExercise.objects.create(
            day=d, exercise=exercise, order=(last + 1) if last is not None else 0, sets=exercise.default_sets,
            reps=exercise.default_reps, rpe=exercise.default_rpe, rest_seconds=exercise.default_rest_seconds,
            tempo=exercise.default_tempo)
        n += 1
    if n:
        program.save(update_fields=["updated_at"])
    return n


# ---------------------------------------------------------------- assigning
def _current(client):
    return ProgramAssignment.objects.filter(client=client, status=AssignmentStatus.ACTIVE).order_by(
        "-start_date").first()


@transaction.atomic
def assign_program(client, program_id, *, actor=None, start_date=None, when="now", notify_client=True):
    program = program_id if isinstance(program_id, Program) else Program.objects.filter(id=program_id).first()
    if program is None or program.archived_at:
        raise ValidationError({"program": ["Pick an active program."]})
    today = timezone.localdate()
    current = _current(client)
    status = AssignmentStatus.ACTIVE
    replaced = None
    if when == "after_current" and current:
        cur_end = current.end_date or current.start_date + timedelta(weeks=current.effective_program.weeks)
        start_date = cur_end + timedelta(days=1)
        status = AssignmentStatus.UP_NEXT
    else:
        start_date = start_date or client.client_profile.start_date or today
        if start_date > today:
            status = AssignmentStatus.UP_NEXT
        elif current:
            current.status = AssignmentStatus.ENDED
            current.end_date = today
            current.end_reason = "replaced"
            current.save(update_fields=["status", "end_date", "end_reason", "updated_at"])
            replaced = current
    a = ProgramAssignment.objects.create(
        client=client, program=program, start_date=start_date, status=status, assigned_by=actor, replaced=replaced,
        end_date=start_date + timedelta(weeks=program.weeks) - timedelta(days=1),
    )
    activity_log("assigned a workout plan", "plan", actor=actor, target=client, target_label=program.name,
                 client=client)
    if notify_client and status == AssignmentStatus.ACTIVE:
        notify(client, "plan_assigned", f"New workout plan: {program.name}", "Open Train to see today's workout.",
               actor=actor, data={"route": "/train"})
    if actor is not None:
        from apps.notifications.staff import team_alert

        team_alert("plan_updated", client, f"{actor.first_name} gave {client.full_name} a workout plan", program.name,
                   notify_event="plan_updated", actor=actor, data={"route": f"/clients/{client.id}"})
    if status == AssignmentStatus.ACTIVE:
        from apps.automations.engine import fire_event

        transaction.on_commit(lambda: fire_event("plan_starts", client, dedupe=f"pa:{a.id}"))
    return a


@transaction.atomic
def set_program_clients(program, client_ids, *, actor):
    """Assign drawer: the program's followers become exactly `client_ids`."""
    from apps.clients.services import visible_clients

    # Only clients this person can see are touched: a trainer saving the drawer never takes the
    # program away from another trainer's clients (they are not in the list they ticked from).
    current = set(ProgramAssignment.objects.filter(program=program, status=AssignmentStatus.ACTIVE,
                                                   client__in=visible_clients(actor))
                  .values_list("client_id", flat=True))
    wanted = set(client_ids)
    added, removed = wanted - current, current - wanted

    clients = {u.id: u for u in visible_clients(actor).filter(id__in=added).select_related("client_profile")}
    for cid in added:
        if cid in clients:
            assign_program(clients[cid], program, actor=actor, start_date=timezone.localdate())
    for a in ProgramAssignment.objects.filter(program=program, status=AssignmentStatus.ACTIVE, client_id__in=removed):
        unassign(a)
    return len([c for c in added if c in clients]), len(removed)


def unassign(a):
    """Take a client off a program. Assigned and taken off the same day with nothing logged (an Undo, a slip):
    it never really ran, so it leaves no Plan history row and the plan it replaced comes back as it was (D-43).
    Otherwise it moves to Plan history as Unassigned."""
    today = timezone.localdate()
    # compare in gym time: created_at is stored in UTC (5:30 behind IST)
    if timezone.localtime(a.created_at).date() == today and not a.workouts.exists():
        prev = a.replaced
        custom = a.custom_program
        a.delete()
        if custom is not None:
            custom.soft_delete()
        if prev is not None and prev.status == AssignmentStatus.ENDED and prev.end_date == today \
                and not ProgramAssignment.objects.filter(client=prev.client, status=AssignmentStatus.ACTIVE).exists():
            prev.status, prev.end_reason = AssignmentStatus.ACTIVE, ""
            prev.end_date = prev.start_date + timedelta(weeks=prev.effective_program.weeks) - timedelta(days=1)
            prev.save(update_fields=["status", "end_reason", "end_date", "updated_at"])
        return
    a.status, a.end_date, a.end_reason = AssignmentStatus.ENDED, today, "unassigned"
    a.save(update_fields=["status", "end_date", "end_reason", "updated_at"])


@transaction.atomic
def customise_for_client(assignment, *, actor):
    """'Edit X for Riya' — the client gets their own copy; the master stays the same."""
    if assignment.custom_program_id:
        return assignment.custom_program
    copy = duplicate_program(assignment.program, actor=actor, name=assignment.program.name, as_master=False,
                             master=assignment.program)
    assignment.custom_program = copy
    assignment.save(update_fields=["custom_program", "updated_at"])
    _relink_logs(assignment, copy)
    activity_log("edited a plan for one client", "plan", actor=actor, target=assignment.client,
                 target_label=copy.name, client=assignment.client)
    return copy


def _relink_logs(assignment, program):
    """Point today's in-progress workout at the matching day of the new tree."""
    for wl in WorkoutLog.objects.filter(assignment=assignment, status=WorkoutLog.Status.IN_PROGRESS,
                                        program_day__isnull=False).select_related("program_day__week"):
        pd = ProgramDay.objects.filter(week__program=program, week__number=wl.program_day.week.number,
                                       weekday=wl.program_day.weekday).first()
        wl.program_day = pd
        wl.save(update_fields=["program_day"])


@transaction.atomic
def tell_plan_changed(program, *, actor, assignments=None):
    """Builder save: the clients doing this plan right now hear "Aman updated your workout plan" (once a day)."""
    from apps.notifications.services import tell_clients

    if assignments is None:
        assignments = ProgramAssignment.objects.filter(program=program, custom_program__isnull=True,
                                                       status=AssignmentStatus.ACTIVE).select_related("client")
    rows = [a for a in assignments if a.status == AssignmentStatus.ACTIVE]
    by = actor.first_name if actor else "Your coach"
    return tell_clients([a.client for a in rows], "workout_plan_updated", f"{by} updated your workout plan",
                        program.name, actor=actor, route="/train", daily_key=f"prog:{program.id}")


@transaction.atomic
def reset_to_master(assignment, *, actor):
    """Back to the master plan. All or nothing: a half-done reset used to answer 500 and then 'work' on the
    second tap (Probid 2026-11-20)."""
    custom = assignment.custom_program
    if not custom:
        return assignment
    assignment.custom_program = None
    assignment.save(update_fields=["custom_program", "updated_at"])
    _relink_logs(assignment, assignment.program)
    custom.soft_delete()
    activity_log("reset a plan to master", "plan", actor=actor, target=assignment.client,
                 target_label=assignment.program.name, client=assignment.client)
    tell_plan_changed(assignment.program, actor=actor, assignments=[assignment])
    return assignment


def end_assignment(assignment, *, actor):
    assignment.status = AssignmentStatus.ENDED
    assignment.end_date = timezone.localdate()
    assignment.end_reason = "ended"
    assignment.save(update_fields=["status", "end_date", "end_reason", "updated_at"])
    activity_log("ended a plan", "plan", actor=actor, target=assignment.client,
                 target_label=assignment.effective_program.name, client=assignment.client)
    from apps.notifications.services import tell_clients

    tell_clients([assignment.client], "plan_ended", "Your workout plan has ended",
                 f"{assignment.effective_program.name} · {actor.first_name if actor else 'Your coach'} will set what is next",
                 actor=actor, route="/train")


def roll_assignments(today=None):
    """Daily: up-next plans start; finished plans end. Returns (started, ended)."""
    from apps.automations.engine import fire_event

    today = today or timezone.localdate()
    ended = 0
    for a in ProgramAssignment.objects.filter(status=AssignmentStatus.ACTIVE, end_date__lt=today):
        a.status = AssignmentStatus.ENDED
        a.save(update_fields=["status", "updated_at"])
        fire_event("plan_ends", a.client, dedupe=f"pa-end:{a.id}")
        ended += 1
    started = 0
    for a in ProgramAssignment.objects.filter(status=AssignmentStatus.UP_NEXT, start_date__lte=today) \
            .select_related("client", "program"):
        ProgramAssignment.objects.filter(client=a.client, status=AssignmentStatus.ACTIVE).update(
            status=AssignmentStatus.ENDED, end_date=today - timedelta(days=1))
        a.status = AssignmentStatus.ACTIVE
        a.save(update_fields=["status", "updated_at"])
        notify(a.client, "plan_assigned", f"New workout plan: {a.program.name}", "It starts today.",
               data={"route": "/train"})
        fire_event("plan_starts", a.client, dedupe=f"pa:{a.id}")
        started += 1
    return started, ended


# ---------------------------------------------------------------- logging
def today_plan(client, day=None):
    """Train tab: the week strip and today's planned day."""
    from apps.clients.metrics import active_program, program_day_for

    day = day or timezone.localdate()
    pa = active_program(client, day)
    # two weeks (Probid 30 Nov): last week and this week, Monday first, whatever day is picked
    today = timezone.localdate()
    monday = today - timedelta(days=today.weekday() + 7)
    # the strip ticks the dates a workout was really finished on (Probid 9 Dec): Wednesday with Thursday's workout
    # done is ticked, Thursday (its workout moved) is not
    worked = set(WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.COMPLETED, part_of=None, date__gte=monday,
                                           date__lte=monday + timedelta(days=13)).values_list("date", flat=True))
    from apps.clients.metrics import swap_map

    swapped = swap_map(client.id, monday, monday + timedelta(days=13))  # tracker Q3
    strip = []
    for i in range(14):
        d = monday + timedelta(days=i)
        pd = program_day_for(pa, d)
        strip.append({"date": d, "name": pd.name if pd else "", "is_rest": (pd is None) or pd.is_rest,
                      "done": d in worked, "today": d == day, "swapped_with": swapped.get(d)})
    pd = program_day_for(pa, day)
    week = (day - pa.start_date).days // 7 + 1 if pa else None
    return pa, pd, strip, week


def last_performance(client, exercise_ids, *, before=None, exclude=None):
    """'Prev' column and 'Last time: 40 kg × 6': the best working set of the last workout per exercise.
    `before` (a date) keeps only workouts before that day and `exclude` leaves one workout out: Edit workout and
    yesterday's log show what was done before that workout, not after it (Probid 19 Nov)."""
    out = {}
    rows = SetLog.objects.filter(workout__client=client, workout__status=WorkoutLog.Status.COMPLETED,
                                 exercise_id__in=exercise_ids, done=True, is_warmup=False)
    if before is not None:
        rows = rows.filter(workout__date__lt=before)
    if exclude is not None:
        rows = rows.exclude(workout_id=exclude)
    rows = (rows
            .order_by("exercise_id", "-workout__date", "set_number")
            .values("exercise_id", "workout_id", "set_number", "weight_kg", "reps", "seconds", "bpm", "rpe",
                    "set_type", "is_bodyweight", "workout__date"))
    for r in rows:
        ex = r["exercise_id"]
        bucket = out.setdefault(ex, {"workout": r["workout_id"], "sets": []})
        if bucket["workout"] == r["workout_id"]:
            bucket["sets"].append({"set": r["set_number"], "weight_kg": r["weight_kg"], "reps": r["reps"],
                                   "seconds": r["seconds"], "bpm": r["bpm"], "rpe": r["rpe"], "type": r["set_type"],
                                   "bw": r["is_bodyweight"], "date": r["workout__date"]})
    return {k: v["sets"] for k, v in out.items()}


def personal_bests(client, exercise_ids):
    """Heaviest working set per exercise ('PR 45 kg × 6'); for timed holds the longest one ('PR 40 s')."""
    base = SetLog.objects.filter(workout__client=client, exercise_id__in=exercise_ids, done=True, is_warmup=False,
                                 workout__status=WorkoutLog.Status.COMPLETED)
    rows = (base.filter(weight_kg__isnull=False, is_bodyweight=False)
            .values("exercise_id").annotate(best=Max("weight_kg")))
    best = {r["exercise_id"]: r["best"] for r in rows}
    out = {}
    for ex, w in best.items():
        s = base.filter(exercise_id=ex, weight_kg=w, is_bodyweight=False).order_by("-reps").first()
        out[ex] = {"weight_kg": w, "reps": s.reps if s else None}
    for r in (base.filter(exercise__log_type="time", seconds__isnull=False).exclude(exercise_id__in=list(out))
              .values("exercise_id").annotate(best=Max("seconds"))):
        out[r["exercise_id"]] = {"seconds": r["best"]}
    return out


@transaction.atomic
def done_days(client, lo=None, hi=None):
    """Planned days that are done: a finished workout on that day, or a missed day caught up later (its
    `for_date`, Vimal 9 Dec 2026). A catch-up does not count for the day it was done on."""
    from django.db.models.functions import Coalesce

    q = WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.COMPLETED).annotate(
        plan_date=Coalesce("for_date", "date"))
    if lo is not None:
        q = q.filter(plan_date__gte=lo)
    if hi is not None:
        q = q.filter(plan_date__lte=hi)
    return set(q.values_list("plan_date", flat=True))


def catch_up_window(today=None):
    """Days whose workout can be done today: any day of THIS week (Monday to Sunday) but today; never last week
    (Vimal 9 Dec 2026; Probid 9 Dec: "flexible", earlier and later days). Today itself is excluded by callers."""
    today = today or timezone.localdate()
    monday = today - timedelta(days=today.weekday())
    return monday, monday + timedelta(days=6)


def worked_on(client, day):
    """A workout was finished on this day (its own or another day's). One workout a day (Probid 9 Dec). The rest
    of an earlier workout done later (`part_of`, Probid 23 Dec) does not count."""
    return WorkoutLog.objects.filter(client=client, date=day, status=WorkoutLog.Status.COMPLETED,
                                     part_of=None).exists()


def free_past_days(client, today=None):
    """Days of this week before today with no workout finished on them (one workout a day): where a remaining
    workout can be logged afterwards (Probid 26 Dec)."""
    today = today or timezone.localdate()
    lo, _ = catch_up_window(today)
    busy = set(WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.COMPLETED, part_of=None,
                                         date__range=(lo, today)).values_list("date", flat=True))
    return [lo + timedelta(days=i) for i in range((today - lo).days) if lo + timedelta(days=i) not in busy]


def log_here(client, day, today=None):
    """Probid 1 Jan 2027: a free day of this week before today (a rest day, or a missed one) where another day's
    workout was done: today's, a later one or another missed one. Each counts for its own day. Empty when the day
    already has a workout or a workout is running."""
    today = today or timezone.localdate()
    if day not in free_past_days(client, today):
        return []
    if WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.IN_PROGRESS).exists():
        return []
    items, _ = remaining_workouts(client, today, with_today=True)
    return [x for x in items if x["date"] != day]


def left_exercises(wl):
    """Planned exercises of a finished workout that have no ticked set yet, in it or in its later parts (Probid 23
    Dec 2026: "Remaining" on the day card and in Edit workout). An exercise skipped and replaced is not left."""
    if wl.program_day_id is None or wl.part_of_id is not None or wl.status != WorkoutLog.Status.COMPLETED:
        return []
    done_pe, done_ex = set(), set()
    for s in SetLog.objects.filter(models.Q(workout=wl) | models.Q(workout__part_of=wl,
                                                                   workout__status=WorkoutLog.Status.COMPLETED),
                                   done=True):
        done_pe.add(s.program_exercise_id)
        done_ex.add(s.exercise_id)
    replaced = {str(x.get("program_exercise") or x.get("exercise")) for x in (wl.skipped or []) if x.get("replaced_by")}
    return [e for e in wl.program_day.exercises.select_related("exercise")
            if e.id not in done_pe and e.exercise_id not in done_ex and str(e.id) not in replaced
            and str(e.exercise_id) not in replaced]


def can_log_left(wl, today=None):
    """The rest of a finished workout can be logged now: its planned day is in this week (Monday to Sunday, like
    Remaining), something is left, and no workout is running. Not limited by "one workout a day"."""
    today = today or timezone.localdate()
    lo, hi = catch_up_window(today)
    plan_day = wl.for_date or wl.date
    return bool(lo <= plan_day <= hi and plan_day <= today and left_exercises(wl)
                and not WorkoutLog.objects.filter(client=wl.client, status=WorkoutLog.Status.IN_PROGRESS).exists())


def start_part(client, parent):
    """Log the rest of [parent] now: a new workout on today with only its left exercises, counted for the same
    planned day. The earlier log stays as it was."""
    rows = left_exercises(parent)
    wl = WorkoutLog.objects.create(client=client, assignment=parent.assignment, program_day=parent.program_day,
                                   name=parent.name, part_of=parent, for_date=parent.for_date or parent.date,
                                   date=timezone.localdate(), sets_planned=sum(e.sets for e in rows))
    SetLog.objects.bulk_create([
        SetLog(workout=wl, program_exercise=e, exercise=e.exercise, set_number=n, weight_kg=e.target_weight_kg,
               is_bodyweight=e.exercise.log_type == "bodyweight_reps")
        for e in rows for n in range(1, e.sets + 1)])
    return wl


def remaining_workouts(client, today=None, with_today=False):
    """Remaining page (Probid 9 Dec): this week's planned workouts not done yet, Monday to Sunday. Today's own one
    is on today's card, so it is listed only once another day's workout was done today (it was pushed out).
    [with_today] lists today's own one too (Probid 1 Jan 2027: the client page, so today's workout can be logged on
    an earlier free day, e.g. Friday's done on the rest day Thursday)."""
    from apps.clients.metrics import active_program, program_day_for

    today = today or timezone.localdate()
    lo, hi = catch_up_window(today)
    done = done_days(client, lo, hi)
    busy = worked_on(client, today)
    out = []
    for i in range(7):
        d = lo + timedelta(days=i)
        if d in done or (d == today and not busy and not with_today):
            continue
        pd = program_day_for(active_program(client, d), d)
        if pd is None or not pd.has_workout:
            continue
        rows = list(pd.exercises.all())
        if not rows:
            continue
        out.append({"date": d, "program_day": pd.id, "name": pd.title, "exercises": len(rows),
                    "sets": sum(e.sets for e in rows), "past": d < today, "today": d == today})
    return out, busy


def week_status(client, today=None, week_of=None):
    """Client profile → Plans → Workout, "This week" (Probid 9 Dec): planned workouts done / remaining, and which
    were done on another day (moved: "Thu's Lower A done on Wed"). [week_of] = any day of an earlier week: what was
    left undone that week ("not_done": nothing carries to the next week)."""
    from apps.clients.metrics import active_program, program_day_for

    today = today or timezone.localdate()
    lo, hi = catch_up_window(today)
    past = False
    if week_of is not None:
        wlo, whi = catch_up_window(week_of)
        if whi < lo:
            lo, hi, past = wlo, whi, True
    if past:
        busy = False
        done_set = done_days(client, lo, hi)
        remaining = []
        for i in range(7):
            d = lo + timedelta(days=i)
            pd = program_day_for(active_program(client, d), d)
            if d not in done_set and pd is not None and pd.has_workout and pd.exercises.exists():
                rows = list(pd.exercises.all())
                remaining.append({"date": d, "program_day": pd.id, "name": pd.title, "exercises": len(rows),
                                  "sets": sum(e.sets for e in rows), "past": True, "today": False})
    else:
        remaining, busy = remaining_workouts(client, today)
    planned = 0
    for i in range(7):
        d = lo + timedelta(days=i)
        pd = program_day_for(active_program(client, d), d)
        if pd is not None and pd.has_workout and pd.exercises.exists():
            planned += 1
    moved = [{"id": str(w.id), "name": w.name, "for_date": w.for_date, "date": w.date}
             for w in WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.COMPLETED, part_of=None,
                                                for_date__range=(lo, hi)).order_by("date")]
    live = WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.IN_PROGRESS).exists()
    # each date of the week as it really went (Probid 9 Dec): what was done ON it (its own, or another day's
    # workout: "Thursday's Lower A"), or where its own went ("done on Wed"), else missed / remaining / upcoming / rest
    logs = list(WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.COMPLETED, part_of=None)
                .filter(models.Q(date__range=(lo, hi)) | models.Q(for_date__range=(lo, hi))))
    rem_dates = {r["date"] for r in remaining}
    days = []
    for i in range(7):
        d = lo + timedelta(days=i)
        pd = program_day_for(active_program(client, d), d)
        has = pd is not None and pd.has_workout and pd.exercises.exists()
        on = next((w for w in logs if w.date == d and w.for_date is None), None) or next(
            (w for w in logs if w.date == d and w.for_date), None)
        away = next((w for w in logs if w.for_date == d and w.date != d), None)
        if on is not None:
            st = "done_for" if on.for_date else "done"
        elif away is not None:
            st = "moved"
        elif not has:
            st = "rest"
        elif past:
            st = "not_done"  # the week ended with it undone (never carried to the next week)
        elif d < today:
            st = "missed"  # still in Remaining until Sunday
        elif d == today:
            st = "pushed" if d in rem_dates else "today"  # pushed = another day's workout was done today
        else:
            st = "upcoming"
        rows = list(pd.exercises.all()) if has else []
        days.append({"date": d, "planned": (pd.title if has else ""), "status": st,
                     "done_name": on.name if on else "", "done_for": on.for_date if on else None,
                     "done_on": away.date if away and on is None else None, "workout": str(on.id) if on else None,
                     # the client's week list (Probid 9 Dec, design B): numbers for each row, and Start as today
                     "program_day": pd.id if has else None, "exercises": len(rows),
                     "sets": sum(e.sets for e in rows),
                     "duration_seconds": on.duration_seconds if on else 0,
                     # with the rest of it logged later (Probid 23 Dec): 16 of 16, not 10 of 16
                     "sets_done": (on.sets_done + sum(p.sets_done for p in on.parts.all()
                                                      if p.status == WorkoutLog.Status.COMPLETED)) if on else 0,
                     "sets_planned": on.sets_planned if on else 0,
                     "can_start": bool(has and not past and st in ("missed", "upcoming") and not busy and not live)})
    return {"from": lo, "to": hi, "planned": planned, "done": len(done_days(client, lo, hi)),
            "remaining": remaining, "moved": moved, "today_done": busy, "days": days, "past": past}


def start_workout(client, *, program_day=None, name="", for_date=None):
    open_one = WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.IN_PROGRESS).first()
    if open_one:
        return open_one, False  # "Leaving this screen does not stop it"
    from apps.clients.metrics import active_program

    pa = active_program(client)
    planned_sets = 0
    if program_day is not None:
        planned_sets = sum(e.sets for e in program_day.exercises.all())
        name = name or program_day.title
    wl = WorkoutLog.objects.create(client=client, assignment=pa, program_day=program_day, name=name or "Workout",
                                   sets_planned=planned_sets, for_date=for_date, date=timezone.localdate())
    if program_day is not None:
        sets = []
        for e in program_day.exercises.select_related("exercise"):
            for n in range(1, e.sets + 1):
                sets.append(SetLog(workout=wl, program_exercise=e, exercise=e.exercise, set_number=n,
                                   weight_kg=e.target_weight_kg,
                                   is_bodyweight=e.exercise.log_type == "bodyweight_reps"))
        SetLog.objects.bulk_create(sets)
    return wl, True


@transaction.atomic
def set_skipped(wl, rows):
    """Store the skipped exercises (with names, so history reads well even if an exercise is renamed later)."""
    ids = {r["exercise"] for r in rows} | {r["replaced_by"] for r in rows if r.get("replaced_by")}
    names = dict(Exercise.objects.filter(id__in=ids).values_list("id", "name"))
    wl.skipped = [{
        "exercise": str(r["exercise"]), "program_exercise": r.get("program_exercise"),
        "name": names.get(r["exercise"], ""), "reason": (r.get("reason") or "").strip(),
        "replaced_by": str(r["replaced_by"]) if r.get("replaced_by") else None,
        "replaced_name": names.get(r.get("replaced_by"), "") if r.get("replaced_by") else "",
    } for r in rows if r["exercise"] in names]
    wl.save(update_fields=["skipped", "updated_at"])


def _changed_set(a, b):
    """Two set values as (exercise, kg, reps, secs, bpm, type, bw, done) differ (numbers compared as numbers)."""
    def norm(t):
        return tuple(float(x) if isinstance(x, (int, float, Decimal)) and not isinstance(x, bool) else x
                     for x in t)
    return norm(a) != norm(b)


def save_state(wl, data):
    """The logger saves the whole workout as it is now: timer start / pause and every set.

    Sets match by id, else by the app's key (a set added offline), so sending the same state twice changes
    nothing. Sets not in the list are deleted. Returns the ids of sets that are a new best."""
    if "started_at" in data:
        wl.started_at = data["started_at"]
    if "paused_at" in data:
        wl.paused_at = data["paused_at"]
    wl.save(update_fields=["started_at", "paused_at", "updated_at"])
    if "skipped" in data:
        set_skipped(wl, data["skipped"])
    if "order" in data:
        wl.order = list(dict.fromkeys(str(x) for x in data["order"]))
        wl.save(update_fields=["order", "updated_at"])
    have = {s.id: s for s in wl.sets.all()}
    by_key = {s.client_key: s for s in have.values() if s.client_key}
    pe_ids = set(ProgramExercise.objects.filter(day=wl.program_day).values_list("id", flat=True)) \
        if wl.program_day_id else set()
    keep, new_best = set(), []
    now = timezone.now()
    for row in data["sets"]:
        s = have.get(row.get("id")) or by_key.get(row.get("key") or "")
        if s is None:
            s = SetLog(workout=wl, client_key=(row.get("key") or "")[:40])
        was_done = s.done
        fresh = s.pk is None
        before = (s.exercise_id, s.weight_kg, s.reps, s.seconds, s.bpm, s.set_type, s.is_bodyweight, s.done)
        s.exercise = row["exercise"]
        pe = row.get("program_exercise")
        s.program_exercise_id = pe if pe in pe_ids else None
        s.set_number = row["set_number"]
        for f in ("weight_kg", "reps", "seconds", "bpm", "rpe", "rest_seconds", "rest_planned", "rest_actual"):
            setattr(s, f, row.get(f))
        s.is_bodyweight, s.done = row["is_bodyweight"], row["done"]
        s.set_type, s.is_warmup = row["set_type"], row["is_warmup"]
        if s.done and not was_done:
            s.done_at = row.get("done_at") or now
        elif not s.done:
            s.done_at = None
        # the day this set was typed in, so a set added / changed on a later day shows that day (Probid 5 Dec)
        after = (s.exercise_id, s.weight_kg, s.reps, s.seconds, s.bpm, s.set_type, s.is_bodyweight, s.done)
        if fresh or _changed_set(before, after):
            s.logged_on = timezone.localdate()
        s.is_pr = False
        if s.done and not s.is_warmup and s.weight_kg is not None and not s.is_bodyweight:
            prev = (SetLog.objects.filter(workout__client=wl.client, exercise=s.exercise, done=True, is_warmup=False,
                                          weight_kg__isnull=False, is_bodyweight=False)
                    .exclude(workout=wl).aggregate(m=Max("weight_kg"))["m"])
            s.is_pr = prev is not None and s.weight_kg > prev
        s.save()
        keep.add(s.id)
        if s.is_pr and not was_done:
            new_best.append(s.id)
    wl.sets.exclude(id__in=keep).delete()
    return new_best


def mark_set(set_log, *, done):
    """Tick a set. Returns True when it's a new best (weight) for this exercise."""
    set_log.done = done
    set_log.done_at = timezone.now() if done else None
    is_pr = False
    if done and not set_log.is_warmup and set_log.weight_kg is not None:
        prev = (SetLog.objects.filter(workout__client=set_log.workout.client, exercise=set_log.exercise, done=True,
                                      is_warmup=False, weight_kg__isnull=False)
                .exclude(id=set_log.id).aggregate(m=Max("weight_kg"))["m"])
        is_pr = prev is not None and set_log.weight_kg > prev
    set_log.is_pr = is_pr
    set_log.save(update_fields=["done", "done_at", "is_pr"])
    return is_pr


@transaction.atomic
def finish_workout(wl, *, effort=None, note="", duration_seconds=None, time_breakdown=None, auto=False):
    wl.status = WorkoutLog.Status.COMPLETED
    wl.finished_at = timezone.now()
    if auto:
        last = wl.sets.filter(done=True).order_by("-done_at").first()
        wl.finished_at = last.done_at if last else wl.started_at
    if duration_seconds is None:
        from apps.common.calc import duration_seconds as calc_duration

        duration_seconds = calc_duration(wl.started_at, wl.finished_at)
    # Each finish is one timed part: the workout, then every "Log more sets" addition (its clock starts at 0:00).
    # The total is their sum, so 12 min + 4 min is shown as 16 min, never restarted (tracker F35 / H55).
    seg = {"seconds": int(duration_seconds), "finished_at": wl.finished_at.isoformat()}
    per_ex = {k: int(v) for k, v in (time_breakdown or {}).items() if str(k).startswith("pe:")}
    if per_ex:
        seg["ex"] = per_ex
    if wl.reopened_at:
        earlier = wl.segments or [{"seconds": int(wl.duration_seconds)}]  # finished before parts were kept
        wl.segments = [*earlier, seg]
        merged = dict(wl.time_breakdown or {})
        for k, v in (time_breakdown or {}).items():
            merged[k] = int(merged.get(k) or 0) + int(v)
        wl.time_breakdown = merged
    else:
        wl.segments = [seg]
        wl.time_breakdown = time_breakdown or wl.time_breakdown
    wl.duration_seconds = sum(int(s.get("seconds") or 0) for s in wl.segments)
    # finishing again after "Log more sets" keeps the effort and note already sent
    wl.effort = effort if effort is not None else wl.effort
    wl.note = note or wl.note or ""
    wl.sets_done = wl.sets.filter(done=True, is_warmup=False).count()
    wl.sets_planned = max(wl.sets_planned, wl.sets.filter(is_warmup=False).count())
    wl.auto_saved = auto
    wl.reopened_at = None
    wl.save()
    wl.sets.filter(done=False).delete()
    client = wl.client
    trainer = client.client_profile.trainer
    activity_log("finished a workout", "workout", actor=None if auto else client, target=wl, target_label=wl.name,
                 client=client, meta={"sets_done": wl.sets_done, "sets_planned": wl.sets_planned,
                                      "seconds": wl.duration_seconds or 0, "volume_kg": _volume_kg(wl)})
    best = wl.sets.filter(is_pr=True).select_related("exercise").order_by("-weight_kg").first()
    if best is not None:
        from apps.notifications.services import notify

        from apps.notifications.staff import coach_notice

        with units.viewing(None):  # the coach reads kg
            what = f"{best.exercise.name} {units.w(best.weight_kg, 2)} × {best.reps or 1}"
        with units.viewing(client):  # the client's push in the client's units (D-105)
            mine = f"{best.exercise.name} {units.w(best.weight_kg, 2)} × {best.reps or 1}"
        notify(client, "personal_best", "New personal best",
               mine + (f" on {wl.name}" if wl.name else ""), data={"route": "/progress"})
        coach_notice(client, "client_personal_best", f"{client.first_name} hit a new personal best", what,
                     route=f"/clients/{client.id}?tab=logs")
    if trainer:
        from apps.notifications.realtime import send_to_user

        # live refresh of the trainer's dashboard / client logs; no push for every workout
        transaction.on_commit(lambda: send_to_user(trainer.id, "client_activity", {
            "client": str(client.id), "kind": "workout_done", "workout": str(wl.id)}))
    return wl


def auto_save_stale_workouts():
    """'If you don't answer, the workout is saved at your last set after 3 hours.'"""
    cutoff = timezone.now() - timedelta(hours=3)
    n = 0
    for wl in WorkoutLog.objects.filter(status=WorkoutLog.Status.IN_PROGRESS, started_at__lt=cutoff) \
            .select_related("client__client_profile"):
        last = wl.sets.filter(done=True).order_by("-done_at").first()
        if last is None:
            if wl.started_at < cutoff:
                wl.status = WorkoutLog.Status.DISCARDED
                wl.save(update_fields=["status"])
            continue
        if last.done_at < cutoff:
            finish_workout(wl, auto=True)
            n += 1
    return n


# ---------------------------------------------------------------- volume
def body_weights(client_id):
    """kg on a day: the latest weigh-in on or before it (else the first one after, else the profile weight).
    Used for bodyweight sets, so a 'Body × 10' set of dead bugs counts towards volume."""
    from bisect import bisect_right

    from apps.checkins.models import WeightLog
    from apps.clients.models import ClientProfile

    rows = list(WeightLog.objects.filter(client_id=client_id).order_by("date").values_list("date", "weight_kg"))
    days = [d for d, _ in rows]
    cp = ClientProfile.objects.filter(user_id=client_id).values("current_weight_kg", "start_weight_kg").first() or {}
    fallback = cp.get("current_weight_kg") or cp.get("start_weight_kg")

    def on(day):
        i = bisect_right(days, day)
        if i:
            return float(rows[i - 1][1])
        if rows:
            return float(rows[0][1])
        return float(fallback) if fallback else None

    return on


def can_edit_program(user, program):
    """D-39: Vimal changes every master plan. A trainer changes one if their access has "Edit gym templates",
    or if they made it themselves and may use templates (so a program they create is theirs to build)."""
    if user.is_admin:
        return True
    if not user.is_trainer:
        return False
    tp = user.trainer_profile
    if tp.has_perm("training.edit_templates"):
        return True
    return program.created_by_id == user.id and tp.has_perm("training.use_templates")


# ─────────────────────────────── Edit a finished workout (tracker H51-H56)

def _shown_start(wl):
    """The start the app shows for a finished workout: its end minus its time (with "Log more sets" parts the
    stored start is the last part's, so it is worked out the same way the total is)."""
    if wl.finished_at is None:
        return wl.started_at
    return wl.finished_at - timedelta(seconds=int(wl.duration_seconds or 0))


def _json(data):
    import json

    from rest_framework.utils.encoders import JSONEncoder

    return json.loads(json.dumps(data, cls=JSONEncoder))


def edit_window_start(today=None):
    """First day whose finished workout can still be edited, or missed workout logged (Probid 5 Dec): any day of
    this week (weeks start on Monday). On a Monday only yesterday (last Sunday) too, never the whole past week."""
    today = today or timezone.localdate()
    return today - timedelta(days=max(today.weekday(), 1))


def _check_times(start, end, *, day=None):
    if start is None or end is None:
        raise ValidationError({"started_at": ["Pick the start and end time."]})
    if end <= start:
        raise ValidationError({"finished_at": ["The end must be after the start."]})
    if (end - start).total_seconds() > 12 * 3600:
        raise ValidationError({"finished_at": ["A workout can be up to 12 hours long."]})
    if end > timezone.now() + timedelta(minutes=1):
        raise ValidationError({"finished_at": ["The end can not be in the future."]})
    if day is not None and timezone.localdate(start) != day:
        raise ValidationError({"started_at": ["The start must be on the day of the workout."]})


def _summary(sets):
    """{exercise id: (name, [(type, weight, reps, seconds, bpm, rest)...])} of the ticked sets."""
    out = {}
    for s in sets:
        if not s.get("done"):
            continue
        out.setdefault(str(s["exercise"]), [s.get("exercise_name") or "", []])[1].append(
            (s.get("set_type") or "normal", str(s.get("weight_kg")), s.get("reps"), s.get("seconds"), s.get("bpm"),
             s.get("rest_seconds")))
    return out


def _set_words(row):
    """One set of [_summary] in words: "60 kg × 8", "BW × 12", "45 s", "12:00 · 132 bpm", "Warm-up 40 kg × 10"."""
    kind, w, reps, secs, bpm, _rest = row
    bits = []
    if secs:
        m, sec = divmod(int(secs), 60)
        bits.append(f"{m}:{sec:02d}" if m else f"{sec} s")
    wt = None
    if w not in (None, "None", ""):
        try:
            wt = units.w(w, 2)
        except ValueError:
            wt = None
    if reps:
        bits.append(f"{wt} × {reps}" if wt else f"{reps} reps")
    elif wt:
        bits.append(wt)
    if bpm:
        bits.append(f"{bpm} bpm")
    text = " · ".join(bits) or "done"
    lead = {"warmup": "Warm-up ", "drop": "Drop ", "failure": "To failure "}.get(kind, "")
    return f"{lead}{text}"


def _clock(t):
    return timezone.localtime(t).strftime("%I:%M %p").lstrip("0").lower() if t else ""


def _changes(before, after, times=None):
    """What an edit changed, old → new, in words for the coach (M73, Probid 1 Dec):
    ["Time: 7:00 am – 7:45 am → 7:10 am – 7:50 am", "Bench Press set 2: 60 kg × 8 → 62.5 kg × 8",
    "Squat: 3 → 4 sets (added 80 kg × 5)", "Lunge: removed (3 sets)", "Plank: added (45 s)"].
    [times]: (old start, old end, new start, new end) when the time moved."""
    out = []
    if times:
        o1, o2, n1, n2 = times
        out.append(f"Time: {_clock(o1)} – {_clock(o2)} → {_clock(n1)} – {_clock(n2)}")
    a, b = _summary(before), _summary(after)
    for k, (name, rows) in a.items():
        if k not in b:
            out.append(f"{name}: removed ({len(rows)} set{'s' if len(rows) != 1 else ''})")
            continue
        new = b[k][1]
        diffs = [f"{name} set {i + 1}: {_set_words(x)} → {_set_words(y)}"
                 for i, (x, y) in enumerate(zip(rows, new)) if x != y and _set_words(x) != _set_words(y)]
        rest_only = not diffs and rows != new and len(rows) == len(new)
        if len(rows) != len(new):
            extra = new[len(rows):] if len(new) > len(rows) else rows[len(new):]
            what = ", ".join(_set_words(x) for x in extra[:3]) + (" …" if len(extra) > 3 else "")
            out.append(f"{name}: {len(rows)} → {len(new)} sets ({'added' if len(new) > len(rows) else 'removed'} {what})")
        out += diffs[:6]
        if len(diffs) > 6:
            out.append(f"{name}: {len(diffs) - 6} more sets changed")
        if rest_only:
            out.append(f"{name}: rest times changed")
    for k, (name, rows) in b.items():
        if k not in a:
            out.append(f"{name}: added ({', '.join(_set_words(x) for x in rows[:3])}{' …' if len(rows) > 3 else ''})")
    return out


@transaction.atomic
def edit_workout(wl, *, started_at, finished_at, sets, actor, skipped=None):
    """Save "Edit workout": new start / end and every set. The workout before the change is kept as a version
    (`WorkoutEdit`), time, sets, volume and bests are worked out again, and the coach is told (H51-H53, H56)."""
    from .serializers import SetLogSerializer, WorkoutLogSerializer

    wl = WorkoutLog.objects.select_for_update().get(id=wl.id)
    if wl.status != WorkoutLog.Status.COMPLETED:
        raise ValidationError({"workout": ["Only a finished workout can be edited."]})
    _check_times(started_at, finished_at)
    before = _json({k: v for k, v in WorkoutLogSerializer(wl).data.items() if k != "form_videos"})
    old_start, old_end = _shown_start(wl), wl.finished_at
    for row in sets:  # the edit page lists only what was done
        row["done"] = True
        row.setdefault("done_at", None)
    old_skips = [(x["exercise"], x["reason"], x["replaced_by"]) for x in (wl.skipped or [])]
    save_state(wl, {"sets": sets, **({"skipped": skipped} if skipped is not None else {})})
    skips_changed = old_skips != [(x["exercise"], x["reason"], x["replaced_by"]) for x in (wl.skipped or [])]
    # sets added on the edit page count as done at the end of the workout, not now
    wl.sets.filter(done=True, done_at__gt=finished_at).update(done_at=finished_at)
    times_changed = (abs((started_at - old_start).total_seconds()) >= 60
                     or abs((finished_at - old_end).total_seconds()) >= 60)
    if times_changed:
        old_total = max(1, int(wl.duration_seconds or 0))
        total = int((finished_at - started_at).total_seconds())
        # one timed part now; the working / rest split keeps its share of the new time (H53)
        wl.time_breakdown = {k: round(int(v) * total / old_total) for k, v in (wl.time_breakdown or {}).items()
                             if str(v).lstrip("-").isdigit()}
        wl.segments = [{"seconds": total, "finished_at": finished_at.isoformat(), "edited": True}]
        wl.duration_seconds = total
        wl.started_at, wl.finished_at = started_at, finished_at
        wl.date = timezone.localdate(started_at)
    wl.sets_done = wl.sets.filter(done=True, is_warmup=False).count()
    wl.sets_planned = max(wl.sets_planned, wl.sets.filter(is_warmup=False).count())
    wl.save()
    after = [_json(SetLogSerializer(s).data) for s in wl.sets.select_related("exercise")]
    changes = _changes(before.get("sets") or [], after,
                       (old_start, old_end, started_at, finished_at) if times_changed else None)
    if skips_changed:
        changes.append("Skipped exercises changed")
    if not changes:
        return wl  # saved with nothing changed: no new version, nothing to tell the coach
    n = (wl.edits.aggregate(m=Max("number"))["m"] or 0) + 1
    WorkoutEdit.objects.create(workout=wl, number=n, by=actor, before=before, changes=changes)
    client = wl.client
    activity_log("edited a workout", "workout", actor=actor, target=wl, target_label=wl.name, client=client,
                 meta={"version": n + 1, "changes": changes})
    trainer = getattr(getattr(client, "client_profile", None), "trainer", None)
    if trainer:
        from apps.notifications.realtime import send_to_user

        transaction.on_commit(lambda: send_to_user(trainer.id, "client_activity", {
            "client": str(client.id), "kind": "workout_edited", "workout": str(wl.id)}))
    return wl


@transaction.atomic
def remove_workout(wl, *, actor):
    """'Delete this workout' on the Edit page (Probid 26 Nov): a workout logged by mistake goes, today's or
    yesterday's only. What it was is kept as a last version (audit); the day shows as not done again."""
    from .serializers import WorkoutLogSerializer

    wl = WorkoutLog.objects.select_for_update().get(id=wl.id)
    if wl.status != WorkoutLog.Status.COMPLETED:
        raise ValidationError({"workout": ["Only a finished workout can be deleted."]})
    if wl.date < edit_window_start():
        raise ValidationError({"workout": ["Only this week's workouts can be deleted."]})
    before = _json({k: v for k, v in WorkoutLogSerializer(wl).data.items() if k != "form_videos"})
    n = (wl.edits.aggregate(m=Max("number"))["m"] or 0) + 1
    WorkoutEdit.objects.create(workout=wl, number=n, by=actor, before=before, changes=["Workout deleted"])
    wl.status = WorkoutLog.Status.DISCARDED
    wl.save(update_fields=["status"])
    wl.sets.all().delete()
    activity_log("deleted a workout", "workout", actor=actor, target=wl, target_label=wl.name, client=wl.client,
                 meta={"date": str(wl.date)})
    return wl


@transaction.atomic
def log_past_workout(user, *, day, program_day, name, started_at, finished_at, sets, skipped=None, for_date=None):
    """A workout missed yesterday, logged afterwards (Probid 17 Nov, tracker H51a): the client fills the sets
    and the start / end time, and it is saved finished, as if done then. [for_date]: another day's workout of this
    week done on [day] (Probid 26 Dec, Remaining → "Log on Thursday"); it counts for that day, like a catch-up."""
    _check_times(started_at, finished_at, day=day)
    if WorkoutLog.objects.filter(client=user, date=day, status=WorkoutLog.Status.COMPLETED,
                                 program_day=program_day, for_date=for_date).exists():
        raise ValidationError({"date": ["This workout is already logged for that day. Edit it instead."]})
    pa, _, _, _ = today_plan(user, for_date or day)
    wl = WorkoutLog.objects.create(
        client=user, assignment=pa, program_day=program_day, date=day, for_date=for_date, started_at=started_at,
        name=(name or (program_day.title if program_day else "Workout"))[:80],
        status=WorkoutLog.Status.COMPLETED, finished_at=finished_at,
        sets_planned=sum(e.sets for e in program_day.exercises.all()) if program_day else 0)
    for row in sets:
        row["done"] = True
        row["done_at"] = finished_at
    save_state(wl, {"sets": sets, **({"skipped": skipped} if skipped else {})})
    total = int((finished_at - started_at).total_seconds())
    wl.segments = [{"seconds": total, "finished_at": finished_at.isoformat()}]
    wl.duration_seconds = total
    wl.sets_done = wl.sets.filter(done=True, is_warmup=False).count()
    wl.sets_planned = max(wl.sets_planned, wl.sets.filter(is_warmup=False).count())
    wl.save()
    activity_log("logged a past workout", "workout", actor=user, target=wl, target_label=wl.name, client=user,
                 meta={"date": day.isoformat(), "sets_done": wl.sets_done,
                       **({"for_date": for_date.isoformat()} if for_date else {})})
    trainer = getattr(getattr(user, "client_profile", None), "trainer", None)
    if trainer:
        from apps.notifications.realtime import send_to_user

        transaction.on_commit(lambda: send_to_user(trainer.id, "client_activity", {
            "client": str(user.id), "kind": "workout_done", "workout": str(wl.id)}))
    return wl


# ---------------------------------------------------------------- exercise details (tracker I59)
def exercise_sessions(client, exercise):
    """Finished workouts of a client that have done sets of this exercise, newest first (History tab)."""
    return (WorkoutLog.objects.filter(client=client, status=WorkoutLog.Status.COMPLETED, sets__exercise=exercise,
                                      sets__done=True).distinct().order_by("-date", "-finished_at"))


def exercise_session_rows(client, exercise, workouts):
    """One row per workout: date, name, its sets of this exercise and their volume (same rule as everywhere: calc)."""
    from apps.common.calc import set_volume

    from .serializers import SetLogSerializer

    body = body_weights(client.id)
    ids = [w.id for w in workouts]
    sets = {}
    for st in SetLog.objects.filter(workout_id__in=ids, exercise=exercise, done=True).order_by("set_number"):
        sets.setdefault(st.workout_id, []).append(st)
    rows = []
    for w in workouts:
        mine = sets.get(w.id, [])
        kg = body(w.date)
        rows.append({
            "id": str(w.id), "date": w.date, "name": w.name,
            "volume": round(sum(set_volume(s, kg) for s in mine), 1),
            "body_kg": kg,
            "sets": [SetLogSerializer(s).data for s in mine],
        })
    return rows


def exercise_details(client, exercise):
    """Exercise details (Overview + Records): times done, last time, and the records with their dates.
    Records: heaviest set, best session volume, best estimated 1RM, and the most reps at each weight."""
    from apps.common import calc

    body = body_weights(client.id)
    by_day = {}
    for st in (SetLog.objects.filter(workout__client=client, workout__status=WorkoutLog.Status.COMPLETED,
                                     exercise=exercise, done=True)
               .select_related("workout").order_by("workout__date", "set_number")):
        by_day.setdefault((st.workout.date, st.workout_id), []).append(st)
    sessions = [(day, sets) for (day, _), sets in by_day.items()]
    rec = calc.records(sessions, body_kg_on=body)
    best_reps = {}
    total_reps, total_volume = 0, 0.0
    for day, sets in sessions:
        kg = body(day)
        for s in sets:
            total_volume += calc.set_volume(s, kg)
            if s.is_warmup or not s.reps:
                continue
            total_reps += s.reps
            if s.weight_kg is None or s.is_bodyweight:
                continue
            w = float(s.weight_kg)
            cur = best_reps.get(w)
            if cur is None or s.reps > cur["reps"]:
                best_reps[w] = {"weight_kg": w, "reps": s.reps, "date": day}
    # Charts (Strong): one point per session, oldest first
    series = []
    best_by_reps = {}
    for day, sets in sessions:
        kg = body(day)
        work = [s for s in sets if not s.is_warmup and s.reps]
        weighted = [s for s in work if s.weight_kg is not None and not s.is_bodyweight]
        e1 = [calc.e1rm(float(s.weight_kg), s.reps) for s in weighted]
        series.append({
            "date": day,
            "e1rm": round(max(e1), 1) if e1 else None,
            "max_weight": max((float(s.weight_kg) for s in weighted), default=None),
            "volume": round(sum(calc.set_volume(s, kg) for s in sets), 1),
            "best_reps": max((s.reps for s in work), default=None),
        })
        # Records table: the heaviest weight done for exactly 1, 2 … 12 reps
        for s in weighted:
            if 1 <= s.reps <= 12:
                cur = best_by_reps.get(s.reps)
                if cur is None or float(s.weight_kg) > cur["weight_kg"]:
                    best_by_reps[s.reps] = {"reps": s.reps, "weight_kg": float(s.weight_kg), "date": day}
    # Bodyweight (+ added weight) and timed exercises (Strong: their own records, lifetime stats and charts)
    added = {"volume": None, "reps": None, "weight": None, "duration": None}
    total_added, total_seconds = 0.0, 0
    for i, (day, sets) in enumerate(sessions):
        work = [s for s in sets if not s.is_warmup]
        add_vol = sum(float(s.weight_kg or 0) * (s.reps or 0) for s in work if s.is_bodyweight)
        secs = sum(s.seconds or 0 for s in work)
        reps = sum(s.reps or 0 for s in work)
        series[i].update({"added_volume": round(add_vol, 1), "total_reps": reps, "duration": secs,
                          "max_duration": max((s.seconds or 0 for s in work), default=0)})
        total_added += add_vol
        total_seconds += secs
        if add_vol and (added["volume"] is None or add_vol > added["volume"]["value"]):
            added["volume"] = {"value": round(add_vol, 1), "date": day}
        for s in work:
            if s.reps and (added["reps"] is None or s.reps > added["reps"]["value"]):
                added["reps"] = {"value": s.reps, "date": day}
            w = float(s.weight_kg or 0) if s.is_bodyweight else 0
            if w and (added["weight"] is None or w > added["weight"]["value"]):
                added["weight"] = {"value": w, "date": day}
            if s.seconds and (added["duration"] is None or s.seconds > added["duration"]["value"]):
                added["duration"] = {"value": s.seconds, "date": day}
    log_type = exercise.log_type
    last = sessions[-1] if sessions else None
    return {
        # weight / bodyweight / duration: which records and charts the page shows
        "kind": {"bodyweight_reps": "bodyweight", "time": "duration", "distance": "duration"}.get(log_type, "weight"),
        "total_added": round(total_added, 1),
        "total_seconds": total_seconds,
        "series": series,
        "times": len(sessions),
        "first_date": sessions[0][0] if sessions else None,
        "total_reps": total_reps,
        "total_volume": round(total_volume, 1),
        "last": {"date": last[0], "sets": [_set_line(s) for s in last[1] if not s.is_warmup]} if last else None,
        "records": {
            "heaviest": rec["heaviest"],
            "best_volume": rec["best_volume"] and {**rec["best_volume"], "volume": round(rec["best_volume"]["volume"], 1)},
            "best_e1rm": rec["best_e1rm"] and {**rec["best_e1rm"], "e1rm": round(rec["best_e1rm"]["e1rm"], 1)},
            "best_reps": sorted(best_reps.values(), key=lambda r: -r["weight_kg"]),
            "by_reps": [best_by_reps[r] for r in sorted(best_by_reps)],
            "max_added_volume": added["volume"],
            "max_reps": added["reps"],
            "max_added": added["weight"],
            "max_duration": added["duration"],
        },
    }


def _set_line(s):
    return {"weight_kg": float(s.weight_kg) if s.weight_kg is not None else None, "reps": s.reps,
            "seconds": s.seconds, "is_bodyweight": s.is_bodyweight, "set_type": s.set_type}


def _volume_kg(wl):
    """Weight × reps of the finished work sets, for the Activity row ("3,240 kg"); 0 when no weights."""
    from django.db.models import F, Sum

    v = wl.sets.filter(done=True, is_warmup=False, weight_kg__isnull=False, reps__gt=0).aggregate(
        v=Sum(F("weight_kg") * F("reps")))["v"]
    return float(v or 0)
