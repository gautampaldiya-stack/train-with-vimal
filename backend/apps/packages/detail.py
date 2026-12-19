"""My package pages (Probid 19 Dec 2026): what a package gave, week by week, and what the client did.

One package's detail, its workout plan (every week's days and exercises, what changed from the week before, each
day Done / Missed with the client's sets) and its meal plan (meals and foods, what the coach changed that week, how
many meals were logged). The client sees their own (a scheduled one too, before it starts, look only; never a draft,
never money); the admin and the client's trainer see the same pages from the client
profile → Package. Week 1 starts on the package's start date (a Monday, D-101).
"""
from collections import defaultdict
from datetime import timedelta

from django.db.models import Q
from django.utils import timezone

from apps.common.utils import dfmt

from .models import ClientPackage


# ---------------------------------------------------------------- who sees what
def client_can_see(cpk, today=None):
    """The client sees every package of theirs that is not a draft: running, finished and scheduled (a scheduled
    one's plans too, before the start, look only; Probid 19 Dec: always shown, no switch)."""
    return cpk.state != ClientPackage.State.DRAFT


def _weeks(cpk):
    """How many weeks the package has: all of them, or up to the day it really ended."""
    return max(1, min(cpk.weeks, (cpk.end_date - cpk.start_date).days // 7 + 1))


def _week_state(start, today):
    if start + timedelta(days=6) < today:
        return "done"
    if start <= today:
        return "this"
    return "later"


def _range(a, b):
    return f"{dfmt(a, '%-d %b')} – {dfmt(b, '%-d %b')}"


# ---------------------------------------------------------------- package detail
def package_detail(cpk, *, for_client):
    from .serializers import ClientPackageSerializer

    today = timezone.localdate()
    d = ClientPackageSerializer(cpk).data
    keep = ("id", "name", "service_type", "weeks", "week", "start_date", "end_date", "days_left", "status", "plans",
            "changes")
    out = {k: d[k] for k in keep if k in d}
    if not for_client:
        out.update({k: d[k] for k in ("price", "amount_paid", "paid_on", "note", "assigned_by_name") if k in d})
    out["can_open_plans"] = (not for_client) or client_can_see(cpk, today)
    out["supplements"] = _supplements(cpk)
    out["habits"] = _habits(cpk)
    return out


def _supplements(cpk):
    sa = cpk.supplement_assignment
    plan = sa.followed if sa else cpk.supplement_plan
    if plan is None:
        return []
    return [{"name": it.name, "line": " · ".join(x for x in (it.dose, it.get_timing_display(), it.how) if x)}
            for it in plan.items.all().order_by("timing", "order")]


def _habits(cpk):
    from apps.habits.models import Habit

    def line(h):  # "8000 steps · Daily", the builder's line
        amount = f"{h.target} {h.unit}".strip() if h.target else ""
        return " · ".join(x for x in [amount, h.get_frequency_display()] if x)

    return [{"name": h.name, "line": line(h)} for h in Habit.all_objects.filter(id__in=cpk.habit_ids or [])]


# ---------------------------------------------------------------- workout plan
def _ex_row(pe):
    from apps.activity.dashboard import _ex_line

    return {"id": pe.exercise_id, "name": pe.exercise.name, "line": _ex_line(pe), "rest": pe.rest_seconds,
            "note": pe.note, "group": pe.superset_group, "circuit": (pe.circuit or {}).get("name", "")}


def _program_assignments(cpk):
    from apps.training.models import ProgramAssignment

    rows = list(ProgramAssignment.objects.filter(client=cpk.client, start_date__lte=cpk.end_date)
                .filter(Q(end_date__isnull=True) | Q(end_date__gte=cpk.start_date))
                .exclude(status="up_next").select_related("program", "custom_program"))
    if cpk.program_assignment_id and all(r.id != cpk.program_assignment_id for r in rows):
        rows.append(cpk.program_assignment)
    return rows


def _assignment_on(rows, day):
    best = None
    for a in rows:
        if a.start_date > day or (a.end_date is not None and a.end_date < day):
            continue
        if best is None or (a.start_date, a.created_at) > (best.start_date, best.created_at):
            best = a
    return best


def _week_days(program, number):
    """{weekday: ProgramDay} of week [number] of [program], exercises loaded."""
    from apps.training.models import ProgramDay

    days = (ProgramDay.objects.filter(week__program=program, week__number=number)
            .prefetch_related("exercises__exercise"))
    return {d.weekday: d for d in days}


WD = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]


def _day_title(d):
    if d is None:
        return "Rest"
    return d.title if d.has_workout else "Rest"


def _workout_changes(prev, cur):
    """Plain lines of what week [cur] does differently from week [prev] ({weekday: ProgramDay})."""
    out = []
    for w in range(7):
        a, b = prev.get(w), cur.get(w)
        at, bt = _day_title(a), _day_title(b)
        a_ex = {pe.exercise_id: pe for pe in (a.exercises.all() if a else [])}
        b_ex = {pe.exercise_id: pe for pe in (b.exercises.all() if b else [])}
        if not a_ex and not b_ex:
            continue
        if (not a_ex) != (not b_ex):
            out.append(f"{WD[w]}: {at} → {bt}")
            continue
        for k, pe in b_ex.items():
            if k not in a_ex:
                out.append(f"{WD[w]}: added {pe.exercise.name}")
            else:
                o = a_ex[k]
                before, now = _ex_row(o)["line"], _ex_row(pe)["line"]
                if before != now:
                    out.append(f"{WD[w]}: {pe.exercise.name} {before} → {now}")
                elif o.rest_seconds != pe.rest_seconds:
                    out.append(f"{WD[w]}: {pe.exercise.name} rest {o.rest_seconds} s → {pe.rest_seconds} s")
        for k, pe in a_ex.items():
            if k not in b_ex:
                out.append(f"{WD[w]}: removed {pe.exercise.name}")
    return out


def _done_exercises(log):
    """What the client did in [log], per exercise in the order done: [{id, name, sets: ["60 kg × 8", ...]}]."""
    from apps.training.services import _set_words

    order, by = [], {}
    for st in sorted(log.sets.all(), key=lambda x: (x.done_at or log.finished_at or log.started_at, x.set_number)):
        if not st.done:
            continue
        if st.exercise_id not in by:
            order.append(st.exercise_id)
            by[st.exercise_id] = {"id": st.exercise_id, "name": st.exercise.name, "sets": []}
        by[st.exercise_id]["sets"].append(_set_words((st.set_type or "normal", str(st.weight_kg), st.reps, st.seconds,
                                                      st.bpm, st.rest_seconds)))
    return [by[e] for e in order]


def workout_view(cpk, *, for_client):
    from apps.clients.metrics import program_day_for
    from apps.training.models import WorkoutLog

    today = timezone.localdate()
    rows = _program_assignments(cpk)
    n_weeks = _weeks(cpk)
    end = cpk.start_date + timedelta(days=7 * n_weeks - 1)
    logs = defaultdict(list)
    for w in (WorkoutLog.objects.filter(client=cpk.client, status="completed")
              .filter(Q(for_date__range=(cpk.start_date, end)) | Q(for_date__isnull=True, date__range=(cpk.start_date, end)))
              .prefetch_related("sets__exercise").order_by("started_at")):
        logs[w.for_date or w.date].append(w)
    weeks, prev, prev_prog = [], None, None
    name = None
    for n in range(1, n_weeks + 1):
        monday = cpk.start_date + timedelta(days=7 * (n - 1))
        if cpk.program_assignment_id or not cpk.program_id:
            a = _assignment_on(rows, monday) or (cpk.program_assignment if cpk.program_assignment_id else None)
        else:
            # not started yet (or builder-only): show the package's own plan, never an older open plan
            a = None
        program = a.effective_program if a else cpk.program
        if program is None:
            weeks.append({"number": n, "start": monday, "end": monday + timedelta(days=6), "label": _range(monday, monday + timedelta(days=6)),
                          "state": _week_state(monday, today), "plan": None, "days": [], "changes": [], "same": None})
            prev = None
            continue
        name = name or program.name
        # each date's planned day the same way Train and Home find it (week of the plan, day swaps)
        cur = {}
        for i in range(7):
            date = monday + timedelta(days=i)
            pd = program_day_for(a, date) if a else _week_days(program, n).get(date.weekday())
            if pd is not None:
                cur[date.weekday()] = pd
        changes = None
        if prev is not None and prev_prog == program.id:
            changes = _workout_changes(prev, cur)
        elif prev is not None:
            changes = [f"New plan: {program.name}"]
        days = []
        for i in range(7):
            date = monday + timedelta(days=i)
            d = cur.get(date.weekday())
            done = [{"id": str(x.id), "name": x.name or _day_title(d),
                     "minutes": round(x.duration_seconds / 60) if x.duration_seconds else None,
                     "sets": sum(1 for s in x.sets.all() if s.done and not s.is_warmup),
                     "exercises": _done_exercises(x),
                     "on": x.date if x.for_date and x.for_date != x.date else None} for x in logs.get(date, [])]
            planned = d is not None and d.has_workout
            in_pkg = cpk.start_date <= date <= cpk.end_date
            status = "done" if done else ("missed" if planned and in_pkg and date < today else
                                          ("today" if planned and date == today else ("planned" if planned else "rest")))
            days.append({"weekday": date.weekday(), "date": date, "title": _day_title(d) if planned else "Rest",
                         "rest_note": d.rest_note if d is not None and not planned else "",
                         "exercises": [_ex_row(pe) for pe in d.exercises.select_related("exercise").order_by("order")]
                         if d is not None else [],
                         "status": status, "done": done})
        weeks.append({"number": n, "start": monday, "end": monday + timedelta(days=6),
                      "label": _range(monday, monday + timedelta(days=6)), "state": _week_state(monday, today),
                      "plan": program.name, "days": days, "changes": changes or [],
                      "same": None if changes is None else not changes,
                      "done": sum(1 for d in days if d["status"] == "done"),
                      "planned": sum(1 for d in days if d["status"] != "rest")})
        prev, prev_prog = cur, program.id
    return {"package": {"id": str(cpk.id), "name": cpk.name, "weeks": cpk.weeks, "start_date": cpk.start_date, "end_date": cpk.end_date},
            "plan": name, "weeks": weeks, "can_open_logs": for_client}


# ---------------------------------------------------------------- meal plan
def _amount(qty, unit):
    """"2 pieces", "1 katori", "150 g" (a unit is named "1 katori": the 1 is not said twice)."""
    q = f"{float(qty):g}"
    if unit in ("g", ""):
        return f"{round(float(qty))} g"
    word = unit[2:] if unit.startswith("1 ") else unit
    plural = {"piece": "pieces", "scoop": "scoops", "plate": "plates", "bowl": "bowls", "slice": "slices",
              "glass": "glasses", "cup": "cups", "katori": "katoris", "handful": "handfuls", "roti": "rotis"}
    return f"{q} {word if float(qty) == 1 else plural.get(word, word)}"


def meal_plan_data(plan):
    """A meal plan as plain data (also what a MealPlanWeek keeps): its meals, each option's foods and numbers."""
    from apps.common.calc import show_g, show_kcal

    meals = []
    for m in plan.meals.all().prefetch_related("options__items__food", "options__items__unit").order_by("time", "order"):
        opts = []
        for o in m.options.all():
            items = []
            for it in o.items.all():
                mac = it.macros()
                items.append({"food": str(it.food_id), "name": it.food.name,
                              "amount": _amount(it.quantity, it.unit.name if it.unit else "g"),
                              "kcal": show_kcal(mac["kcal"]), "protein": show_g(mac["protein"]),
                              "carbs": show_g(mac["carbs"]), "fat": show_g(mac["fat"])})
            opts.append({"name": o.name, "default": o.is_default, "items": items})
        meals.append({"name": m.name, "time": m.time.strftime("%H:%M"), "weekday": m.weekday, "options": opts})
    return {"name": plan.name, "kcal": plan.kcal_target, "meals": meals}


def _key(m):
    return (m.get("weekday"), m["name"].strip().lower())


def meal_changes(before, after):
    """Plain lines of what the coach changed between two meal plan snapshots."""
    if not before or not after:
        return []
    out = []
    if before.get("name") != after.get("name"):
        out.append(f"Plan: {before.get('name')} → {after.get('name')}")
    a = {_key(m): m for m in before.get("meals", [])}
    b = {_key(m): m for m in after.get("meals", [])}

    def where(m):
        return m["name"] + (f" ({WD[m['weekday']]})" if m.get("weekday") is not None else "")

    for k, m in b.items():
        if k not in a:
            out.append(f"Added meal: {where(m)}")
            continue
        o = a[k]
        if o["time"] != m["time"]:
            out.append(f"{where(m)}: time {o['time']} → {m['time']}")
        oi = {(op["name"], i["food"]): i for op in o["options"] for i in op["items"]}
        ni = {(op["name"], i["food"]): i for op in m["options"] for i in op["items"]}
        for ik, it in ni.items():
            if ik not in oi:
                out.append(f"{where(m)}: added {it['name']} {it['amount']}")
            elif oi[ik]["amount"] != it["amount"]:
                out.append(f"{where(m)}: {it['name']} {oi[ik]['amount']} → {it['amount']}")
        for ik, it in oi.items():
            if ik not in ni:
                out.append(f"{where(m)}: removed {it['name']}")
    for k, m in a.items():
        if k not in b:
            out.append(f"Removed meal: {where(m)}")
    return out


def _meal_assignment_week(ma, day):
    return (day - ma.start_date).days // 7 + 1


def record_meal_week(ma, *, after_change=False, today=None):
    """Keep this week's MealPlanWeek: the nightly roll makes it once with the plan as the week begins; a change of the
    coach writes the plan after it (a week first seen after a change has no `before`)."""
    from apps.nutrition.models import MealPlanWeek

    today = today or timezone.localdate()
    if ma.start_date > today:
        return None
    week = _meal_assignment_week(ma, today)
    data = meal_plan_data(ma.followed)
    row = MealPlanWeek.objects.filter(assignment=ma, week=week).first()
    if row is None:
        return MealPlanWeek.objects.create(assignment=ma, week=week, before=None if after_change else data, data=data)
    if after_change and row.data != data:
        row.data = data
        row.save(update_fields=["data", "updated_at"])
    return row


def record_meal_weeks(meal_plan_ids=None):
    """Nightly (roll_plans) for every running meal plan; after a coach's change for the plans it touched."""
    from apps.nutrition.models import MealPlanAssignment

    qs = MealPlanAssignment.objects.filter(status="active", start_date__lte=timezone.localdate()) \
        .select_related("plan", "custom_plan")
    if meal_plan_ids is not None:
        qs = qs.filter(Q(custom_plan_id__in=meal_plan_ids) | Q(plan_id__in=meal_plan_ids, custom_plan__isnull=True))
    n = 0
    for ma in qs:
        try:
            record_meal_week(ma, after_change=meal_plan_ids is not None)
            n += 1
        except Exception:  # one plan's bad row must not stop the others
            import logging

            logging.getLogger(__name__).exception("meal week record failed for %s", ma.id)
    return n


def meals_view(cpk, *, for_client):
    from apps.nutrition.models import MealDayState, MealPlanWeek, meals_on

    today = timezone.localdate()
    ma = cpk.meal_assignment
    plan = ma.followed if ma else cpk.meal_plan
    if plan is None:
        return {"package": {"id": str(cpk.id), "name": cpk.name, "weeks": cpk.weeks}, "plan": None, "weeks": []}
    n_weeks = _weeks(cpk)
    if ma is not None and ma.status == "active" and ma.start_date <= today:
        record_meal_week(ma, today=today)  # this week's start, if the nightly roll has not seen it yet
    snaps = {r.week: r for r in MealPlanWeek.objects.filter(assignment=ma)} if ma else {}
    end = cpk.start_date + timedelta(days=7 * n_weeks - 1)
    logged = defaultdict(int)
    if ma:
        for s in MealDayState.objects.filter(client=cpk.client, date__range=(cpk.start_date, min(end, today)),
                                             status="logged").values_list("date", flat=True):
            logged[s] += 1
    per_day = {w: meals_on(plan, w).count() for w in range(7)}
    weeks = []
    for n in range(1, n_weeks + 1):
        monday = cpk.start_date + timedelta(days=7 * (n - 1))
        sunday = monday + timedelta(days=6)
        state = _week_state(monday, today)
        wk = (monday - ma.start_date).days // 7 + 1 if ma else n
        r = snaps.get(wk)
        changes = meal_changes(r.before, r.data) if r is not None and r.before is not None else []
        upto = min(sunday, today - timedelta(days=1), cpk.end_date)
        planned = sum(per_day[(monday + timedelta(days=i)).weekday()]
                      for i in range(7) if monday + timedelta(days=i) <= upto)
        done = sum(logged[monday + timedelta(days=i)] for i in range(7))
        weeks.append({"number": n, "start": monday, "end": sunday, "label": _range(monday, sunday), "state": state,
                      "changes": changes, "recorded": r is not None and r.before is not None,
                      "logged": done, "planned": planned if state != "later" else 0,
                      "plan": r.data if (r is not None and state == "done") else None})
    return {"package": {"id": str(cpk.id), "name": cpk.name, "weeks": cpk.weeks, "start_date": cpk.start_date, "end_date": cpk.end_date},
            "plan": meal_plan_data(plan), "weeks": weeks}
