"""Tracker 80 (Probid 5 Dec): a change the coach or admin makes to a client's plan shows on the client's phone and in
the other staff screens without a manual refresh.

Every save / delete of a model that shapes what a client sees (their program, meal plan, habits, supplements,
check-in forms and schedules, package, profile toggles and targets) marks the clients it touches. When the
transaction commits, each marked client gets one realtime event `plan_updated` {"kinds": [...]} (Train, Home,
Food, Habits, Check-ins reload) and their trainer and the admins get `client_changed` {"client", "kinds"} (the client
profile reloads). The person who made the change gets nothing: their own screen already shows it.

Plans and forms are shared by id (a library plan, a client's own copy), so those changes are kept by id and turned
into clients only once, at commit, however many rows a big edit saves.
"""
import logging
import threading

from django.db import transaction
from django.db.models.signals import post_delete, post_save

log = logging.getLogger("reflect")
_local = threading.local()


def _pending():
    p = getattr(_local, "p", None)
    if p is None:
        p = _local.p = {"clients": {}, "programs": set(), "meal_plans": set(), "supp_plans": set(), "habits": set(),
                        "forms": set()}
        _local.actor = _actor()
    # inside a transaction: send once it commits; in a request without one: when the request ends (the middleware
    # calls flush); anywhere else (a beat task, the shell): right away
    if transaction.get_connection().in_atomic_block and not getattr(_local, "hooked", False):
        _local.hooked = True
        transaction.on_commit(_flush)
    return p


def _after_add():
    from .middleware import get_current_request

    if not transaction.get_connection().in_atomic_block and get_current_request() is None:
        _flush()


def flush():
    """End of a request (RequestContextMiddleware): send what the request changed."""
    _flush()


def _actor():
    from .middleware import get_current_request

    r = get_current_request()
    u = getattr(r, "user", None) if r is not None else None
    return getattr(u, "id", None) if getattr(u, "is_authenticated", False) else None


def client(client_id, kind):
    if client_id:
        _pending()["clients"].setdefault(client_id, set()).add(kind)
        _after_add()


def by_id(bucket, pk):
    if pk:
        _pending()[bucket].add(pk)
        _after_add()


def _flush():
    p, actor = getattr(_local, "p", None), getattr(_local, "actor", None)
    _local.p = None
    _local.actor = None
    _local.hooked = False
    if not p:
        return
    try:
        _resolve(p)
        _send(p["clients"], actor)
    except Exception:  # best effort: the next load shows it anyway
        log.exception("reflect flush failed")
    if p["meal_plans"]:
        # My package: the plan after the coach's change, for this week's "what changed" (Probid 19 Dec)
        try:
            from apps.packages.detail import record_meal_weeks

            record_meal_weeks(set(p["meal_plans"]))
        except Exception:
            log.exception("reflect: meal plan week")


def _resolve(p):
    from django.db.models import Q

    from apps.checkins.models import Form, FormSchedule
    from apps.habits.models import HabitAssignment, SupplementAssignment
    from apps.nutrition.models import MealPlanAssignment
    from apps.training.models import ProgramAssignment

    cl = p["clients"]

    def add(rows, kind):
        for cid in rows:
            cl.setdefault(cid, set()).add(kind)

    if p["programs"]:
        ids = p["programs"]
        add(ProgramAssignment.objects.filter(status="active").filter(
            Q(custom_program_id__in=ids) | Q(program_id__in=ids, custom_program__isnull=True))
            .values_list("client_id", flat=True), "program")
    if p["meal_plans"]:
        ids = p["meal_plans"]
        add(MealPlanAssignment.objects.filter(status="active").filter(
            Q(custom_plan_id__in=ids) | Q(plan_id__in=ids, custom_plan__isnull=True))
            .values_list("client_id", flat=True), "meal")
    if p["supp_plans"]:
        ids = p["supp_plans"]
        add(SupplementAssignment.objects.filter(active=True).filter(
            Q(custom_plan_id__in=ids) | Q(plan_id__in=ids, custom_plan__isnull=True))
            .values_list("client_id", flat=True), "supplement")
    if p["habits"]:
        add(HabitAssignment.objects.filter(active=True, habit_id__in=p["habits"]).values_list("client_id", flat=True),
            "habit")
    if p["forms"]:
        ids = p["forms"]
        add(Form.objects.filter(id__in=ids, client__isnull=False).values_list("client_id", flat=True), "checkin")
        add(FormSchedule.objects.filter(form_id__in=ids).values_list("client_id", flat=True), "checkin")


def _send(clients, actor):
    if not clients:
        return
    from apps.accounts.models import User
    from apps.notifications.realtime import send_to_user

    rows = {u.id: u for u in User.objects.filter(id__in=list(clients), role="client").select_related("client_profile")}
    admins = list(User.objects.filter(role="admin", status="active").values_list("id", flat=True))
    for cid, kinds in clients.items():
        u = rows.get(cid)
        if u is None:
            continue
        k = sorted(kinds)
        if cid != actor:
            send_to_user(cid, "plan_updated", {"kinds": k})
        prof = getattr(u, "client_profile", None)
        staff = {*admins, *([prof.trainer_id] if prof is not None and prof.trainer_id else [])}
        for sid in staff - {actor}:
            send_to_user(sid, "client_changed", {"client": str(cid), "kinds": k})


# Probid 2026-12-07: what a client logs (food, water, workout, check-in, habit, weight, photos…) shows at once on
# their other devices and in their coach's / the admin's screens. Paths under /me/ that are not news to anyone:
_QUIET = {"account", "exercise-prefs", "home", "reminders", "data-export", "staff-notifications", "activity",
          "library", "compare", "report", "trainer", "sessions"}


def client_wrote(request, response):
    """End of a client's successful write under /api/v1/me/: `data_changed` {kinds} to the client (every device,
    the one that wrote it too: its other pages reload) and `client_changed` {client, kinds} to their trainer and
    the admins. Best effort, never breaks the request."""
    try:
        if request.method in ("GET", "HEAD", "OPTIONS") or response is None or response.status_code >= 400:
            return
        parts = request.path.split("/me/", 1)
        if len(parts) != 2 or not parts[0].endswith("/api/v1"):
            return
        u = getattr(request, "user", None)
        if not getattr(u, "is_authenticated", False) or getattr(u, "role", "") != "client":
            return
        head = parts[1].split("/", 1)[0]
        if not head or head in _QUIET:
            return
        kind = {"food": "food", "food-log": "food", "foods": "food", "workouts": "workout", "train": "workout",
                "checkins": "checkin", "submissions": "checkin", "forms": "checkin", "habits": "habit",
                "supplements": "habit", "measurements": "progress", "weights": "progress", "photos": "progress",
                "progress": "progress", "onboarding": "profile", "package": "package"}.get(head, head)
        from apps.accounts.models import User
        from apps.notifications.realtime import send_to_user

        send_to_user(u.id, "data_changed", {"kinds": [kind]})
        prof = getattr(u, "client_profile", None)
        admins = set(User.objects.filter(role="admin", status="active").values_list("id", flat=True))
        for sid in admins | ({prof.trainer_id} if prof is not None and prof.trainer_id else set()):
            send_to_user(sid, "client_changed", {"client": str(u.id), "kinds": [kind]})
    except Exception:
        log.exception("reflect: client_wrote")


# ─────────────────────────────── which saves count

def _connect():
    from apps.checkins.models import Form, FormSchedule, Question
    from apps.clients.models import ClientProfile
    from apps.habits.models import Habit, HabitAssignment, SupplementAssignment, SupplementItem, SupplementPlan
    from apps.nutrition.models import Meal, MealItem, MealOption, MealPlan, MealPlanAssignment
    from apps.packages.models import ClientPackage
    from apps.training.models import (DaySwap, Program, ProgramAssignment, ProgramDay, ProgramExercise,
                                      ProgramWeek)

    def safe(fn):
        def run(sender, instance, **kw):
            if kw.get("raw"):
                return  # loaddata
            try:
                fn(instance)
            except Exception:
                log.exception("reflect: %s", sender.__name__)
        return run

    pairs = [
        (ProgramAssignment, lambda o: client(o.client_id, "program")),
        (DaySwap, lambda o: client(o.client_id, "program")),
        (Program, lambda o: by_id("programs", o.pk)),
        (ProgramWeek, lambda o: by_id("programs", o.program_id)),
        (ProgramDay, lambda o: by_id("programs", ProgramWeek.objects.filter(pk=o.week_id)
                                     .values_list("program_id", flat=True).first())),
        (ProgramExercise, lambda o: by_id("programs", ProgramDay.objects.filter(pk=o.day_id)
                                          .values_list("week__program_id", flat=True).first())),
        (MealPlanAssignment, lambda o: client(o.client_id, "meal")),
        (MealPlan, lambda o: by_id("meal_plans", o.pk)),
        (Meal, lambda o: by_id("meal_plans", o.plan_id)),
        (MealOption, lambda o: by_id("meal_plans", Meal.objects.filter(pk=o.meal_id)
                                     .values_list("plan_id", flat=True).first())),
        (MealItem, lambda o: by_id("meal_plans", MealOption.objects.filter(pk=o.option_id)
                                   .values_list("meal__plan_id", flat=True).first())),
        (HabitAssignment, lambda o: client(o.client_id, "habit")),
        (Habit, lambda o: by_id("habits", o.pk)),
        (SupplementAssignment, lambda o: client(o.client_id, "supplement")),
        (SupplementPlan, lambda o: by_id("supp_plans", o.pk)),
        (SupplementItem, lambda o: by_id("supp_plans", o.plan_id)),
        (FormSchedule, lambda o: client(o.client_id, "checkin")),
        (Form, lambda o: by_id("forms", o.pk)),
        (Question, lambda o: by_id("forms", o.form_id)),
        (ClientPackage, lambda o: client(o.client_id, "package")),
        # the client's own profile saves (units, theme, last open) are not news to anyone
        (ClientProfile, lambda o: None if _actor() == o.user_id else client(o.user_id, "profile")),
    ]
    for model, fn in pairs:
        h = safe(fn)
        post_save.connect(h, sender=model, weak=False, dispatch_uid=f"reflect-save-{model.__name__}")
        post_delete.connect(h, sender=model, weak=False, dispatch_uid=f"reflect-del-{model.__name__}")
