"""Phone home-screen widgets (D-125): `GET me/widget/`.

One small answer for the four client widgets (Today, Water, Workout, Food) on Android and iPhone. It is built from
the same code as Home (`home_week`, `day_view`, `checkin_today`, `_package_starts`), so a widget never says
something Home does not. It carries today **and tomorrow**, so the widget can turn to the new day at midnight
without the internet; the phone keeps the last answer and shows it offline with its `generated_at` time.
"""
from datetime import timedelta

from django.utils import timezone
from rest_framework import exceptions, serializers
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.common.permissions import IsClient

GLASS_ML = 250  # one glass on the Log water sheet / popup


def _workout(client, d):
    """The day's planned workout as Home's week strip shows it (name, rest, done, in progress)."""
    from apps.clients.metrics import active_program, program_day_for

    from .dashboard import home_week

    from apps.training.models import WorkoutLog

    pa = active_program(client, d)
    w = next(x for x in home_week(client, d, pa) if x["date"] == d)
    pd = program_day_for(pa, d)
    # Big Workout widget (Probid 25 Dec): every exercise with its sets done, the day's sets, last time.
    pes = list(pd.exercises.select_related("exercise").order_by("order")) if pd else []
    log = (WorkoutLog.objects.filter(client=client, date=d).exclude(status=WorkoutLog.Status.DISCARDED)
           .prefetch_related("sets").order_by("-started_at").first())
    done_by = {}
    for st in (log.sets.all() if log else []):
        if st.done and st.program_exercise_id:
            done_by[st.program_exercise_id] = done_by.get(st.program_exercise_id, 0) + 1
    ex_list = [{"name": pe.exercise.name, "line": f"{pe.sets} × {pe.reps or ''}".strip(), "sets": pe.sets,
                "sets_done": min(done_by.get(pe.id, 0), pe.sets)} for pe in pes]
    last = None
    if pd:
        lw = (WorkoutLog.objects.filter(client=client, program_day=pd, status=WorkoutLog.Status.COMPLETED, date__lt=d)
              .order_by("-date", "-finished_at").first())
        if lw:
            last = {"date": lw.date, "minutes": round(lw.duration_seconds / 60)}
    # Rest day (Probid 26 Dec): the next planned workout (within a week) fills the big widget.
    nxt = None
    if pa and not pes:
        for i in range(1, 8):
            nd = d + timedelta(days=i)
            npd = program_day_for(pa, nd)
            nex = list(npd.exercises.select_related("exercise").order_by("order")) if npd else []
            if nex:
                nxt = {"date": nd, "name": npd.title or "Workout",
                       "ex_list": [{"name": pe.exercise.name, "line": f"{pe.sets} × {pe.reps or ''}".strip()} for pe in nex]}
                break
    return {
        "next": nxt,
        "ex_list": ex_list, "sets": sum(e["sets"] for e in ex_list), "sets_done": sum(e["sets_done"] for e in ex_list),
        "last": last,
        "day_id": pd.id if pd else None,  # Start workout → /train/workout?start=<day_id>
        "name": w["name"], "is_rest": w["is_rest"] and not w["rest_work"], "rest_work": w["rest_work"],
        "no_plan": w["no_plan"], "rest_note": w["rest_note"], "kind": w["kind"], "minutes": w["minutes"],
        "exercises": len(w["exercises"]), "exercises_done": w["exercises_done"],
        "done": w["done"], "in_progress": w["in_progress"], "done_line": w["done_line"],
        "program": pa.effective_program.name if pa else None,
    }


def _food(client, d, today):
    """Calories ring, macros left, the next meal not logged yet (today) or the first meal (tomorrow)."""
    from apps.nutrition import services as food
    from apps.nutrition.models import FoodLogEntry

    day = food.day_view(client, d)
    plan, meals = day["plan"], day["meals"]
    if d == today:
        nxt = next((m for m in meals if m["pill"] in ("next", "to_log")), None)
    else:
        nxt = meals[0] if meals else None
    eaten = day["macros"]
    off = sum(float(e.kcal) for e in FoodLogEntry.objects.filter(client=client, date=d)
              .exclude(source=FoodLogEntry.Source.PLAN))

    def left(k):
        t = plan.get(k) if plan else None
        return None if t is None else max(round(float(t) - float(eaten.get(k) or 0)), 0)

    done = sum(m["pill"] in ("logged", "skipped") for m in meals)
    return {
        "has_plan": plan is not None, "plan_name": plan["name"] if plan else "",
        "kcal_target": day["ring"]["target"], "kcal_eaten": day["ring"]["eaten"], "kcal_left": day["ring"]["left"],
        "kcal_off_plan": food.show_kcal(off),
        "protein": {"eaten": eaten.get("protein"), "target": plan.get("protein") if plan else None, "left": left("protein")},
        "carbs": {"eaten": eaten.get("carbs"), "target": plan.get("carbs") if plan else None, "left": left("carbs")},
        "fat": {"eaten": eaten.get("fat"), "target": plan.get("fat") if plan else None, "left": left("fat")},
        "meals": len(meals), "meals_done": done, "all_logged": bool(meals) and done == len(meals),
        "next_meal": {"id": nxt["id"], "name": nxt["name"], "time": nxt["time"], "kcal": nxt["kcal"],
                      "pill": nxt["pill"], "foods": ", ".join(i["name"] for i in nxt["items"])} if nxt else None,
        "water": day["water"],
    }


def _checkin(client, today):
    """Today row of the Today widget: the daily check-in (due / sent), else an open weekly one, else nothing."""
    from .dashboard import checkin_today

    c = checkin_today(client, today)
    if not c:
        return None
    if c.get("form"):
        return {"kind": "daily", "title": "Daily check-in", "status": c["status"], "questions": c["questions"],
                "due": c["due"]}
    w = c.get("weekly")
    if w and w["open"] and not w["sent"]:
        return {"kind": "weekly", "title": "Weekly check-in", "status": "late" if w["late"] else "pending",
                "questions": None, "due": w["due"]}
    return None


def widget_day(client, d, today):
    from .dashboard import _package_starts

    return {
        "date": d, "today": d == today,
        "workout": _workout(client, d),
        "food": _food(client, d, today),
        "checkin": _checkin(client, today) if d == today else None,
        "package_starts": _package_starts(client, d),
    }


def _auth():
    from apps.accounts.authentication import SessionJWTAuthentication, WidgetTokenAuthentication

    return [WidgetTokenAuthentication, SessionJWTAuthentication]


class ClientWidgetView(APIView):
    """`GET me/widget/` (client only): today + tomorrow for the phone home-screen widgets (D-125). The app asks with
    its login; the widget, with the app closed, asks with its widget key (`Authorization: Widget <key>`)."""

    authentication_classes = _auth()
    permission_classes = [IsClient]

    def get(self, request):
        from apps.gym.models import GymSettings

        u = request.user
        today = timezone.localdate()
        return Response({
            "generated_at": timezone.now(),
            "first_name": u.first_name,
            "accent": GymSettings.load().accent_color,
            "glass_ml": GLASS_ML,
            "days": [widget_day(u, today, today), widget_day(u, today + timedelta(days=1), today)],
        })


class WidgetTokenView(APIView):
    """`POST me/widget/token/` (app, logged in as a client): a new widget key for this device's login session. An
    older key of the same session stops working. The key is shown once; only its SHA-256 is kept."""

    permission_classes = [IsClient]

    def post(self, request):
        import hashlib
        import secrets

        from apps.accounts.models import UserSession, WidgetToken

        sid = request.auth.get("sid") if request.auth is not None and hasattr(request.auth, "get") else None
        session = UserSession.objects.filter(id=sid, user=request.user, revoked_at__isnull=True).first() if sid else None
        if session is None:
            raise exceptions.PermissionDenied("Sign in again to add the widget.")
        raw = secrets.token_urlsafe(32)
        WidgetToken.objects.filter(session=session).delete()
        WidgetToken.objects.create(user=request.user, session=session,
                                   token_hash=hashlib.sha256(raw.encode()).hexdigest())
        return Response({"token": raw}, status=201)


class WidgetWaterView(APIView):
    """`POST me/widget/water/ {"total": ml, "date": "YYYY-MM-DD"}`: the widget's Log water popup saves the day's
    total, the same rules as the app's Log water sheet (today and yesterday only, water habit assigned, 0–10 L).
    Send an `Idempotency-Key` so a retry after a lost answer is not saved twice."""

    authentication_classes = _auth()
    permission_classes = [IsClient]

    def post(self, request):
        from apps.nutrition import services
        from apps.common.utils import sync_day

        day = sync_day(request.data.get("date"))
        if day < timezone.localdate() - timedelta(days=1):
            raise serializers.ValidationError("You can log water for today and yesterday only.")
        if services.water_habit(request.user, day) is None:
            raise serializers.ValidationError("Water habit is not assigned to you yet.")
        try:
            total = int(request.data.get("total"))
        except (TypeError, ValueError):
            raise serializers.ValidationError({"total": ["Send the day's total in ml."]})
        if not 0 <= total <= 10000:
            raise serializers.ValidationError({"total": ["Between 0 and 10 L."]})
        w = services.add_water(request.user, 0, day=day, total=total)
        return Response({"ml": w.ml, "date": day})
