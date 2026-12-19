from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.clients.services import get_visible_client as _visible
from apps.common.permissions import IsClient, IsStaff

from . import services
from .models import SERVICE_TYPES, ClientPackage
from .serializers import ClientPackageSerializer, PackageWriteSerializer


class PackageOptionsView(APIView):
    """Pickers for the package builder: service types, week presets, and the plans it can bundle."""

    permission_classes = [IsStaff]

    def get(self, request):
        from apps.habits.models import Habit, SupplementPlan
        from apps.nutrition.models import MealPlan
        from apps.training.models import Program

        from django.db.models import Count

        def program_line(p):
            return " · ".join(x for x in [f"{p.weeks} weeks", f"{p.days_per_week} days a week",
                                          p.get_level_display() if p.level != "any" else ""] if x)

        def habit_line(h):
            amount = f"{h.target} {h.unit}".strip() if h.target else ""
            return " · ".join(x for x in [amount, h.get_frequency_display()] if x)

        sp = SupplementPlan.objects.filter(is_master=True).annotate(n=Count("items")).order_by("name")
        return Response({
            "service_types": SERVICE_TYPES,
            "weeks": [4, 12, 26],
            # every list has a `line` for the builder's plan lists (Probid 2 Dec: lists with search, not dropdowns)
            "programs": [{"id": str(p.id), "name": p.name, "weeks": p.weeks, "line": program_line(p)}
                         for p in Program.objects.filter(is_master=True, archived_at__isnull=True).order_by("name")],
            "meal_plans": [{"id": str(p.id), "name": p.name,
                            "line": " · ".join(x for x in [f"{p.kcal_target:,} kcal" if p.kcal_target else "",
                                                           p.get_diet_display()] if x)}
                           for p in MealPlan.objects.filter(is_master=True).order_by("name")],
            "supplement_plans": [{"id": str(p.id), "name": p.name,
                                  "line": f"{p.n} {'supplement' if p.n == 1 else 'supplements'}"} for p in sp],
            "habits": [{"id": str(h.id), "name": h.name, "icon": h.icon, "line": habit_line(h)}
                       for h in Habit.objects.order_by("name")],
        })


def get_visible_client(user, client_pk):
    from django.http import Http404

    try:
        return _visible(user, client_pk)
    except Exception:
        raise Http404


def _page(client):
    today = timezone.localdate()
    rows = list(ClientPackage.objects.filter(client=client).select_related(
        "program", "meal_plan", "supplement_plan", "assigned_by",
        "program_assignment__program", "program_assignment__custom_program", "meal_assignment__plan",
        "meal_assignment__custom_plan", "supplement_assignment__plan", "supplement_assignment__custom_plan"))
    ser = lambda xs: ClientPackageSerializer(xs, many=True).data  # noqa: E731
    current = [r for r in rows if r.status(today) in ("active", "ending_soon")]
    return {
        "current": ser(current),
        "up_next": ser(sorted([r for r in rows if r.status(today) == "scheduled"], key=lambda r: r.start_date)),
        "drafts": ser([r for r in rows if r.status(today) == "draft"]),
        "history": ser([r for r in rows if r.status(today) == "completed"]),
        "at_risk": services.at_risk_reason(client, today),
    }


class ClientPackagesView(APIView):
    """Client profile → Package: current, up next (Scheduled), drafts and history; POST assigns one."""

    permission_classes = [IsStaff]

    def get(self, request, client_pk):
        return Response(_page(get_visible_client(request.user, client_pk)))

    def post(self, request, client_pk):
        client = get_visible_client(request.user, client_pk)
        s = PackageWriteSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = dict(s.validated_data)
        services.assign(client, actor=request.user, name=d.pop("name"), weeks=d.pop("weeks"),
                        start_date=d.pop("start_date", None), draft=d.pop("draft"), notify_client=d.pop("notify"), **d)
        return Response(_page(client), status=201)


class ClientPackageView(APIView):
    permission_classes = [IsStaff]

    def _get(self, request, client_pk, pk):
        client = get_visible_client(request.user, client_pk)
        return client, get_object_or_404(ClientPackage, pk=pk, client=client)

    def patch(self, request, client_pk, pk):
        client, cpk = self._get(request, client_pk, pk)
        s = PackageWriteSerializer(data=request.data, partial=True)
        s.is_valid(raise_exception=True)
        d = dict(s.validated_data)
        d.pop("draft", None)
        services.update(cpk, actor=request.user, **d)
        return Response(_page(client))

    def delete(self, request, client_pk, pk):
        client, cpk = self._get(request, client_pk, pk)
        services.remove(cpk, actor=request.user)
        return Response(_page(client))


class ClientPackageActionView(ClientPackageView):
    """POST …/schedule/ (Draft → Scheduled) and …/end/ (end a running package today).
    GET …/detail/, …/workout/, …/meals/: the same pages the client sees in My package (Probid 19 Dec), for any
    package of the client (past, running, scheduled or draft)."""

    def get(self, request, client_pk, pk, what):
        from django.http import Http404

        from . import detail

        views = {"detail": detail.package_detail, "workout": detail.workout_view, "meals": detail.meals_view}
        if what not in views:
            raise Http404
        _, cpk = self._get(request, client_pk, pk)
        return Response(views[what](cpk, for_client=False))

    def post(self, request, client_pk, pk, what):
        from django.http import Http404

        if what not in ("schedule", "end"):
            raise Http404
        client, cpk = self._get(request, client_pk, pk)
        if what == "schedule":
            services.schedule(cpk, actor=request.user)
        else:
            services.end_now(cpk, actor=request.user)
        return Response(_page(client))


CLIENT_KEYS = ("id", "name", "service_type", "weeks", "week", "start_date", "end_date", "days_left", "status", "plans")


def client_package_page(client, today=None):
    """What the client sees of their packages (no money): the running one, the next one ("Your plan starts on …")
    and the completed ones. Used by `me/package/` and the More / Profile page (`me/account/` → package)."""
    today = today or timezone.localdate()
    cur, nxt = services.current_package(client, today), services.next_package(client, today)
    row = lambda p: p and {k: v for k, v in ClientPackageSerializer(p).data.items() if k in CLIENT_KEYS}  # noqa: E731
    past = ClientPackage.objects.filter(client=client, state=ClientPackage.State.ENDED).order_by("-end_date")
    upcoming = (ClientPackage.objects.filter(client=client, state=ClientPackage.State.ON, start_date__gt=today)
                .order_by("start_date"))
    return {"current": row(cur), "next": row(nxt), "upcoming": [row(p) for p in upcoming[:10]],
            "history": [row(p) for p in past[:10]], "history_count": past.count()}


class MyPackageView(APIView):
    """Client app → My package: the running package and the next one ("Your plan starts on …"), with what each
    gives, its weeks and dates. History too (completed ones)."""

    permission_classes = [IsClient]

    def get(self, request):
        return Response(client_package_page(request.user))


class MyPastPackagesView(APIView):
    """My package → Past: every finished package, 10 at a time (`?offset=`)."""

    permission_classes = [IsClient]

    def get(self, request):
        try:
            offset = max(0, int(request.query_params.get("offset", 0)))
        except ValueError:
            offset = 0
        qs = ClientPackage.objects.filter(client=request.user, state=ClientPackage.State.ENDED).order_by("-end_date")
        rows = [{k: v for k, v in ClientPackageSerializer(p).data.items() if k in CLIENT_KEYS}
                for p in qs[offset:offset + 10]]
        return Response({"count": qs.count(), "offset": offset, "results": rows})


class MyPackageDetailView(APIView):
    """My package → one package (`me/package/<id>/`) and its plans (`…/workout/`, `…/meals/`): the client's own,
    never a draft; a scheduled one's plans too (look only, Probid 19 Dec)."""

    permission_classes = [IsClient]

    def get(self, request, pk, what="detail"):
        from django.http import Http404

        from . import detail

        views = {"detail": detail.package_detail, "workout": detail.workout_view, "meals": detail.meals_view}
        if what not in views:
            raise Http404
        cpk = get_object_or_404(ClientPackage.objects.exclude(state=ClientPackage.State.DRAFT), pk=pk,
                                client=request.user)
        return Response(views[what](cpk, for_client=True))
