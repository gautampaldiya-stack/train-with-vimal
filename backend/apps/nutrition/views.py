from datetime import timedelta
from decimal import Decimal

from django.core.cache import cache
from django.db import transaction
from django.db.models import Count, Q
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_date
from drf_spectacular.utils import extend_schema
from rest_framework import mixins, serializers, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.activity.services import log as activity_log
from apps.clients.services import get_visible_client, visible_clients
from apps.common.mixins import SoftDeleteViewMixin
from apps.common.calc import show_kcal
from apps.common.permissions import HasTrainerPermission, IsClient, IsStaff
from apps.common.utils import data_url_file, sync_day, sync_time

from . import importer, services, swaps
from .models import (
    FOOD_GROUPS,
    Diet,
    Food,
    FoodImportJob,
    FoodLogEntry,
    FoodUnit,
    Meal,
    MealDayState,
    MealItem,
    MealPlan,
    MealPlanAssignment,
    meals_on,
)
from .serializers import (
    UNIT_SUGGESTIONS,
    ClientMealDaySerializer,
    CustomFoodSerializer,
    FoodLogSerializer,
    FoodPickSerializer,
    FoodSerializer,
    FoodUnitSerializer,
    LogFoodSerializer,
    MealPlanCardSerializer,
    MealPlanDetailSerializer,
    MealStructureSerializer,
)
from .swaps import amount_label, match_percent, same_kcal_amount, same_kcal_grams


def _staff_or_404(user, client_id):
    try:
        return get_visible_client(user, client_id)
    except Exception:
        from django.http import Http404

        raise Http404


# ---------------------------------------------------------------- foods
class FoodViewSet(SoftDeleteViewMixin, viewsets.ModelViewSet):
    """Food library (staff). Clients search foods through /me/foods/."""

    serializer_class = FoodSerializer
    permission_classes = [IsStaff, HasTrainerPermission]
    required_permissions = {"create": "nutrition.foods", "partial_update": "nutrition.foods",
                            "update": "nutrition.foods", "destroy": "nutrition.foods",
                            "duplicate": "nutrition.foods", "import_check": "nutrition.foods",
                            "import_run": "nutrition.foods"}
    search_fields = ["name", "brand"]
    ordering_fields = ["name", "kcal", "protein", "carbs", "fat", "updated_at"]
    ordering = ["name"]
    http_method_names = ["get", "post", "patch", "delete"]

    def get_queryset(self):
        qs = Food.objects.filter(owner_client__isnull=True).select_related("default_unit").prefetch_related(
            "units", "swaps")
        p = self.request.query_params
        g = p.get("group")
        if g == "mine":
            qs = qs.filter(source=Food.Source.TEAM)
        elif g in FOOD_GROUPS:
            qs = qs.filter(group=g)
        if p.get("diet"):
            qs = qs.filter(diet=p["diet"])
        return qs

    @action(detail=False)
    def counts(self, request):
        qs = Food.objects.filter(owner_client__isnull=True)
        if request.query_params.get("diet"):
            qs = qs.filter(diet=request.query_params["diet"])
        by = dict(qs.values_list("group").annotate(n=Count("id")))
        return Response({"all": qs.count(), "mine": qs.filter(source=Food.Source.TEAM).count(),
                         **{g: by.get(g, 0) for g in FOOD_GROUPS}, "unit_suggestions": UNIT_SUGGESTIONS})

    def list(self, request, *args, **kwargs):
        qs = self.filter_queryset(self.get_queryset())
        page = self.paginate_queryset(qs)
        rows = page if page is not None else list(qs)
        # "Used in" for the whole page in one query: master plans and the meals that use each food.
        used = {}
        for fid, plan, meal in (MealItem.objects.filter(food__in=rows, option__meal__plan__is_master=True,
                                                        option__meal__plan__deleted_at__isnull=True)
                                .order_by("option__meal__plan__name", "option__meal__time")
                                .values_list("food_id", "option__meal__plan__name", "option__meal__name").distinct()):
            meals = used.setdefault(fid, {}).setdefault(plan, [])
            if meal not in meals:
                meals.append(meal)
        for f in rows:
            u = used.get(f.id, {})
            f._used_in = list(u)
            f._used_tip = [f"{p} · {', '.join(m)}" for p, m in u.items()]
        data = self.get_serializer(rows, many=True).data
        return self.get_paginated_response(data) if page is not None else Response(data)

    def perform_destroy(self, instance):
        if instance.source == Food.Source.BUILTIN:
            raise PermissionDenied("Built-in foods can't be deleted. Duplicate it to make your own.")
        instance.soft_delete()
        activity_log("deleted a food", "plan", actor=self.request.user, target=instance, target_label=instance.name)

    def perform_create(self, serializer):
        food = serializer.save(source=Food.Source.TEAM, created_by=self.request.user)
        activity_log("added a food", "plan", actor=self.request.user, target=food, target_label=food.name)

    def perform_update(self, serializer):
        food = serializer.save()
        activity_log("edited a food", "plan", actor=self.request.user, target=food, target_label=food.name)

    @action(detail=True, url_path="delete-preview")
    def delete_preview(self, request, pk=None):
        food = self.get_object()
        return Response({"plans": MealPlan.objects.filter(meals__options__items__food=food).distinct().count()})

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        src = self.get_object()
        data = FoodSerializer(src).data
        data["name"] = f"{src.name} (copy)"[:120]
        data["units"] = [{"name": u["name"], "grams": u["grams"]} for u in data["units"]]
        data["default_unit_name"] = data["default_unit"]["name"] if data["default_unit"]["id"] else ""
        s = FoodSerializer(data=data)
        s.is_valid(raise_exception=True)
        food = s.save(source=Food.Source.TEAM, created_by=request.user)
        return Response(FoodSerializer(food).data, status=201)

    @action(detail=True, url_path="used-in")
    def used_in(self, request, pk=None):
        food = self.get_object()
        rows = (MealItem.objects.filter(food=food).select_related("option__meal__plan")
                .values_list("option__meal__plan_id", "option__meal__plan__name", "option__meal__name",
                             "option__name").distinct())
        return Response([{"plan": str(p), "plan_name": pn, "meal": m, "option": o} for p, pn, m, o in rows])

    @action(detail=True, url_path="swap-options")
    def swap_options(self, request, pk=None):
        """'Add alternative' → Pick an alternative: same group (or `scope=all`), best match % first (top 8).
        `grams`: how much of this food is planned; each row gets the amount giving the same calories (`quantity`
        in `unit`, its default unit, else grams). `client_diet`: only foods that fit that diet. `exclude`: food ids
        already picked (comma separated). `q`: search the whole library by name (Probid 30 Nov). Same group: top 8; All foods / a search: up to 60."""
        food = self.get_object()
        p = request.query_params
        qs = (Food.objects.filter(owner_client__isnull=True).exclude(id=food.id)
              .select_related("default_unit").prefetch_related("units"))
        term = (p.get("q") or "").strip()
        if term:
            qs = qs.filter(name__icontains=term)
        elif p.get("scope", "group") == "group":
            qs = qs.filter(group=food.group)
        # All foods shows a long list (Probid 30 Nov: "sare foods nahi aa rahe"); a search shows every match
        cap = 8 if not term and p.get("scope", "group") == "group" else 60
        fits = {"veg": ["veg", "vegan"], "egg": ["veg", "vegan", "egg"],
                "vegan": ["vegan"]}.get(p.get("client_diet", ""))
        if fits:
            qs = qs.filter(diet__in=fits)
        skip = [x for x in p.get("exclude", "").split(",") if x]
        if skip:
            try:
                qs = qs.exclude(id__in=skip)
            except Exception:
                pass
        try:
            grams = float(p.get("grams") or 100)
        except ValueError:
            grams = 100.0
        kcal = float(food.kcal) * grams / 100
        rows = []
        for m, f in sorted(((match_percent(food, f), f) for f in qs[:2000]), key=lambda t: (-t[0], t[1].name)):
            q, u = same_kcal_amount(kcal, f)
            g = q * float(u.grams) if u else q
            if not term and (g > 1000 or (u is not None and q > 10)):  # nobody eats 22 cups of black coffee instead
                continue
            if len(rows) == cap:
                break
            rows.append({**FoodPickSerializer(f).data, "match": m, "same_kcal_grams": same_kcal_grams(food, grams, f),
                         "quantity": q, "unit": u.id if u else None, "unit_name": u.name if u else "g",
                         "amount": amount_label(q, u), "grams": round(g, 1), "macros": f.per_grams(Decimal(str(g)))})
        return Response(rows)

    @action(detail=True, methods=["post"], url_path="units")
    def add_unit(self, request, pk=None):
        """'+ Add a unit in the food library' (meal editor's unit menu): {name, grams} → the new FoodUnit.
        Open to anyone who may edit foods or meal plans."""
        u = request.user
        if u.is_trainer and not (u.trainer_profile.has_perm("nutrition.foods")
                                 or u.trainer_profile.has_perm("nutrition.meal_plans")):
            raise PermissionDenied("Your access does not include foods. Ask Vimal for more access.")
        food = self.get_object()
        s = FoodUnitSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        name, grams = s.validated_data["name"], s.validated_data["grams"]
        if food.units.filter(name__iexact=name).exists():
            raise serializers.ValidationError({"name": [f"{food.name} already has {name}."]})
        if food.units.count() >= 12:
            raise serializers.ValidationError({"name": ["Up to 12 units."]})
        unit = FoodUnit.objects.create(food=food, name=name, grams=grams)
        activity_log("added a unit to a food", "plan", actor=u, target=food, target_label=f"{food.name} · {name}")
        return Response({"id": unit.id, "name": unit.name, "grams": unit.grams}, status=201)

    # -------- Excel import
    @action(detail=False, methods=["post"], url_path="import/check", parser_classes=[MultiPartParser, FormParser])
    def import_check(self, request):
        f = request.FILES.get("file")
        if not f:
            raise serializers.ValidationError({"file": ["Choose a file first — Excel or CSV"]})
        if f.size > 5 * 1024 * 1024:
            raise serializers.ValidationError({"file": ["The file is over 5 MB."]})
        try:
            job = importer.check(f, user=request.user)
        except ValueError as e:
            raise serializers.ValidationError({"file": [str(e)]})
        return Response({"id": str(job.id), "summary": job.summary, "rows": job.rows})

    @action(detail=False, methods=["post"], url_path=r"import/(?P<job_id>[0-9a-f-]+)/run",
            parser_classes=[JSONParser])
    def import_run(self, request, job_id=None):
        job = get_object_or_404(FoodImportJob, id=job_id, created_by=request.user)
        d = request.data
        if d.get("duplicates", "skip") not in ("skip", "update", "new"):
            raise serializers.ValidationError({"duplicates": ["Pick skip, update or new."]})
        try:
            c, u, s = importer.run(job, duplicates=d.get("duplicates", "skip"), kcal_choice=d.get("kcal_choice"),
                                   eggs_eggetarian=d.get("eggs_eggetarian", True), group_map=d.get("group_map"),
                                   diet_map=d.get("diet_map"), user=request.user)
        except ValueError as e:
            raise serializers.ValidationError(str(e))
        # "imported 3 foods", "updated 16 foods from Excel", "imported 3 foods · updated 16" (never "0 foods")
        def n(x):
            return f"{x} food{'' if x == 1 else 's'}"
        if c and u:
            verb, label = "imported", f"{n(c)} · updated {u}"
        elif u:
            verb, label = "updated", f"{n(u)} from Excel"
        else:
            verb, label = "imported", f"{n(c)} from Excel" if c else "no new foods from Excel"
        activity_log(verb, "plan", actor=request.user, target_label=label, meta={"created": c, "updated": u})
        return Response({"created": c, "updated": u, "skipped": s})

    @action(detail=False, methods=["post"], url_path=r"import/(?P<job_id>[0-9a-f-]+)/undo")
    def import_undo(self, request, job_id=None):
        job = get_object_or_404(FoodImportJob, id=job_id, created_by=request.user,
                                status=FoodImportJob.Status.IMPORTED)
        importer.undo(job)
        return Response(status=204)

    @action(detail=False, url_path="import/template")
    def import_template(self, request):
        resp = HttpResponse(importer.template_xlsx(),
                            content_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
        resp["Content-Disposition"] = 'attachment; filename="food-import-template.xlsx"'
        return resp


# ---------------------------------------------------------------- meal plans
class MealPlanViewSet(SoftDeleteViewMixin, viewsets.ModelViewSet):
    permission_classes = [IsStaff, HasTrainerPermission]
    search_fields = ["name"]
    ordering = ["-updated_at"]
    http_method_names = ["get", "post", "patch", "put", "delete"]

    # Making, duplicating and assigning need "Meal plans"; changing a plan needs `can_edit_meal_plan` (D-39 rule).
    _TEAM_ACTIONS = ("create", "duplicate", "assign", "version_note", "reset_client", "remove_client")

    def check_permissions(self, request):
        super().check_permissions(request)
        u = request.user
        if u.is_trainer and request.method not in ("GET", "HEAD", "OPTIONS") and self.action in self._TEAM_ACTIONS:
            if not u.trainer_profile.has_perm("nutrition.meal_plans"):
                raise PermissionDenied("Your access does not include meal plans. Ask Vimal for more access.")

    def check_object_permissions(self, request, obj):
        super().check_object_permissions(request, obj)
        if request.method not in ("GET", "HEAD", "OPTIONS") and self.action not in self._TEAM_ACTIONS \
                and not services.can_edit_meal_plan(request.user, obj):
            raise PermissionDenied("Only Vimal or a trainer with “Edit master templates” can change this plan. "
                                   "Duplicate it to make your own.")

    def _visible_assignments(self):
        qs = MealPlanAssignment.objects.filter(status="active")
        if self.request.user.is_trainer:
            qs = qs.filter(client__in=visible_clients(self.request.user))
        return qs

    def _counts_for(self, plans):
        """Clients, custom versions and 3 avatars per plan, counting only clients the viewer can see."""
        ids = [p.id for p in plans]
        n, custom, prev = {}, {}, {}
        for a in self._visible_assignments().filter(plan_id__in=ids).select_related("client").order_by("-created_at"):
            n[a.plan_id] = n.get(a.plan_id, 0) + 1
            if a.version_note or a.custom_plan_id:
                custom[a.plan_id] = custom.get(a.plan_id, 0) + 1
            lst = prev.setdefault(a.plan_id, [])
            if len(lst) < 3:
                lst.append(a.client)
        names = {}
        for pid, name in Meal.objects.filter(plan_id__in=ids, weekday__isnull=True).values_list("plan_id", "name"):
            names.setdefault(pid, []).append(name)
        for p in plans:
            p.n_clients, p.n_custom, p._preview_clients = n.get(p.id, 0), custom.get(p.id, 0), prev.get(p.id, [])
            p._meal_names = names.get(p.id, [])

    def list(self, request, *args, **kwargs):
        qs = self.filter_queryset(self.get_queryset())
        page = self.paginate_queryset(qs)
        rows = page if page is not None else list(qs)
        self._counts_for(rows)
        data = MealPlanCardSerializer(rows, many=True, context=self.get_serializer_context()).data
        return self.get_paginated_response(data) if page is not None else Response(data)

    def retrieve(self, request, *args, **kwargs):
        p = self.get_object()
        self._counts_for([p])
        return Response(MealPlanDetailSerializer(p, context=self.get_serializer_context()).data)

    def get_queryset(self):
        qs = MealPlan.objects.filter(is_master=True).select_related("created_by").annotate(  # client copies never show
            n_meals=Count("meals", distinct=True),
            n_options=Count("meals__options", distinct=True),
        )
        if self.request.query_params.get("diet"):
            qs = qs.filter(diet=self.request.query_params["diet"])
        if self.action == "retrieve":
            qs = qs.prefetch_related("meals__options__items__food__units", "meals__options__items__unit",
                                     "meals__options__items__food__default_unit")
        return qs

    def get_serializer_class(self):
        return MealPlanDetailSerializer if self.action in ("retrieve", "structure") else MealPlanCardSerializer

    @action(detail=False)
    def counts(self, request):
        by = dict(MealPlan.objects.filter(is_master=True).values_list("diet").annotate(n=Count("id")))
        u = request.user
        can = lambda k: u.is_admin or (u.is_trainer and u.trainer_profile.has_perm(k))  # noqa: E731
        foods = Food.objects.filter(owner_client__isnull=True).count()
        # what the page offers this person: New plan / Duplicate / Assign, Create food / Import, edit every plan
        return Response({"all": sum(by.values()), **by, "foods": foods,
                         "can": {"create": can("nutrition.meal_plans"), "assign": can("nutrition.meal_plans"),
                                 "foods": can("nutrition.foods"), "edit_all": can("training.edit_templates")}})

    def create(self, request, *args, **kwargs):
        s = MealPlanCardSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = s.validated_data
        p = services.new_plan(name=d["name"], diet=d.get("diet", "veg"), actor=request.user)
        activity_log("created a meal plan", "plan", actor=request.user, target=p, target_label=p.name)
        p = self.get_queryset().get(id=p.id)
        self._counts_for([p])
        return Response(MealPlanDetailSerializer(p, context=self.get_serializer_context()).data, status=201)

    def perform_update(self, serializer):
        p = serializer.save()
        if p.status == MealPlan.Status.PUBLISHED:
            p.has_unpublished_changes = True
            p.save(update_fields=["has_unpublished_changes"])
        self._counts_for([p])

    def perform_destroy(self, instance):
        ended = list(MealPlanAssignment.objects.filter(plan=instance, status__in=["active", "up_next"])
                     .values_list("id", "status"))
        with transaction.atomic():
            instance.soft_delete()
            MealPlanAssignment.objects.filter(id__in=[i for i, _ in ended]).update(
                status="ended", end_date=timezone.localdate(), end_reason="ended")
        # Undo (restore) puts these clients back on the plan.
        cache.set(f"meal-plan-unassigned:{instance.id}", [(i, st) for i, st in ended], 60 * 60)
        activity_log("deleted a meal plan", "plan", actor=self.request.user, target=instance,
                     target_label=instance.name)

    @action(detail=True, methods=["post"])
    def restore(self, request, pk=None):
        """The delete toast's Undo: the plan comes back and the clients it was taken from follow it again."""
        p = MealPlan.all_objects.filter(pk=pk, is_master=True, deleted_at__isnull=False).first()
        if p is None:
            return Response({"error": {"code": "not_found", "message": "Nothing to restore."}}, status=404)
        self.check_object_permissions(request, p)
        ended = cache.get(f"meal-plan-unassigned:{p.id}") or []
        with transaction.atomic():
            p.restore()
            for aid, st in ended:
                MealPlanAssignment.objects.filter(id=aid, plan=p, status="ended").update(
                    status=st, end_date=None, end_reason="")
        cache.delete(f"meal-plan-unassigned:{p.id}")
        p = self.get_queryset().get(id=p.id)
        self._counts_for([p])
        return Response(MealPlanCardSerializer(p, context=self.get_serializer_context()).data)

    @action(detail=True, url_path="delete-preview")
    def delete_preview(self, request, pk=None):
        p = self.get_object()
        return Response({"clients": MealPlanAssignment.objects.filter(plan=p, status="active").count()})

    @extend_schema(request=MealStructureSerializer)
    @action(detail=True, methods=["put"])
    def structure(self, request, pk=None):
        plan = self.get_object()
        s = MealStructureSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        services.sync_meals(plan, s.validated_data["meals"], s.validated_data.get("days"))
        if plan.status == MealPlan.Status.PUBLISHED and not plan.has_unpublished_changes:
            plan.has_unpublished_changes = True
            plan.save(update_fields=["has_unpublished_changes"])
        p = self.get_queryset().get(id=plan.id)
        self._counts_for([p])
        return Response(MealPlanDetailSerializer(p, context=self.get_serializer_context()).data)

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        p = services.duplicate_plan(self.get_object(), actor=request.user)
        p = self.get_queryset().get(id=p.id)
        self._counts_for([p])
        return Response(MealPlanCardSerializer(p, context=self.get_serializer_context()).data, status=201)

    @action(detail=True, url_path="publish-preview")
    def publish_preview(self, request, pk=None):
        p = self.get_object()
        rows = MealPlanAssignment.objects.filter(plan=p, status="active")
        return Response({"clients": rows.count(),
                         "custom": rows.filter(~Q(version_note="") | Q(custom_plan__isnull=False)).count()})

    @action(detail=True, methods=["post"])
    def publish(self, request, pk=None):
        n = services.publish(self.get_object(), actor=request.user)
        return Response({"sent_to": n})

    @action(detail=True)
    def clients(self, request, pk=None):
        p = self.get_object()
        visible = set(visible_clients(request.user).values_list("id", flat=True))
        rows = MealPlanAssignment.objects.filter(plan=p, status="active").select_related(
            "client__client_profile__trainer", "custom_plan")

        def day(a):
            """What the client's day adds up to (tracker 79): their own copy's foods, else the master's."""
            f = a.custom_plan or p
            return {"kcal": f.kcal_target, "protein": f.protein_g, "carbs": f.carbs_g, "fat": f.fat_g}

        return Response([{"assignment": a.id, "id": str(a.client_id), "full_name": a.client.full_name, "day": day(a),
                          "initials": a.client.initials, "avatar_color": a.client.avatar_color,
                          "custom": bool(a.version_note or a.custom_plan_id), "version_note": a.version_note,
                          "trainer": a.client.client_profile.trainer.full_name
                          if a.client.client_profile.trainer else None}
                         for a in rows if a.client_id in visible])

    @action(detail=False, url_path="assign-options")
    def assign_options(self, request):
        """Assign to clients list in the Meal plan builder: every client this person can see and their meal plan."""
        current = {a.client_id: (str(a.plan_id), a.plan.name) for a in
                   MealPlanAssignment.objects.filter(status="active").select_related("plan")}
        rows = visible_clients(request.user).filter(status__in=["active", "paused"]).select_related(
            "client_profile__trainer").order_by("full_name")
        return Response([{"id": str(u.id), "full_name": u.full_name, "initials": u.initials,
                          "avatar_color": u.avatar_color,
                          "trainer": u.client_profile.trainer.full_name if u.client_profile.trainer else None,
                          "plan": current.get(u.id, (None, None))[0], "plan_name": current.get(u.id, (None, None))[1]}
                         for u in rows])

    @action(detail=True, methods=["post"])
    def assign(self, request, pk=None):
        ids = request.data.get("clients")
        if not isinstance(ids, list):
            raise serializers.ValidationError({"clients": ["Send a list of clients."]})
        added, removed = services.set_plan_clients(self.get_object(), ids, actor=request.user)
        return Response({"added": added, "removed": removed})

    def _assignment(self, pk, client_id):
        a = MealPlanAssignment.objects.filter(plan_id=pk, client_id=client_id, status="active").first()
        if a is None or not visible_clients(self.request.user).filter(id=client_id).exists():
            from django.http import Http404

            raise Http404
        return a

    @action(detail=True, methods=["put"], url_path=r"clients/(?P<client_id>[0-9a-f-]+)/version-note")
    def version_note(self, request, pk=None, client_id=None):
        a = self._assignment(pk, client_id)
        note = (request.data.get("version_note") or "").strip()
        if len(note) > 1000:
            raise serializers.ValidationError({"version_note": ["Keep it under 1,000 characters."]})
        a.version_note = note
        a.save(update_fields=["version_note", "updated_at"])
        return Response({"version_note": a.version_note, "custom": bool(note)})

    @action(detail=True, methods=["post"], url_path=r"clients/(?P<client_id>[0-9a-f-]+)/reset")
    def reset_client(self, request, pk=None, client_id=None):
        a = self._assignment(pk, client_id)
        return Response({"previous_note": services.reset_client_copy(a, actor=request.user)})

    @action(detail=True, methods=["post"], url_path=r"clients/(?P<client_id>[0-9a-f-]+)/remove")
    def remove_client(self, request, pk=None, client_id=None):
        services.unassign(self._assignment(pk, client_id))
        return Response(status=204)


class ClientMealPlanViewSet(viewsets.ViewSet):
    """Client profile → Plans → Meal plan slot: current, Up next and history; assign one plan; end it."""

    permission_classes = [IsStaff]

    def _client(self):
        return _staff_or_404(self.request.user, self.kwargs["client_pk"])

    def _check_write(self, request):
        if request.user.is_trainer and not request.user.trainer_profile.has_perm("nutrition.meal_plans"):
            raise PermissionDenied("Your access does not include meal plans. Ask Vimal for more access.")

    @staticmethod
    def row(a):
        p = a.plan
        f = a.followed
        return {"id": a.id, "plan": p.id, "plan_name": p.name, "diet": p.diet, "diet_label": p.get_diet_display(),
                "kcal": p.kcal_target, "protein_g": p.protein_g, "carbs_g": p.carbs_g, "fat_g": p.fat_g,
                "meals": meals_on(f, timezone.localdate().weekday()).count(), "version_note": a.version_note,
                "custom": bool(a.version_note or a.custom_plan_id), "copy": a.custom_plan_id,
                "start_date": a.start_date, "end_date": a.end_date, "status": a.status,
                "assigned_by": a.assigned_by.full_name if a.assigned_by else None}

    def list(self, request, client_pk=None):
        rows = list(MealPlanAssignment.objects.filter(client=self._client())
                    .select_related("plan", "custom_plan", "assigned_by")
                    .order_by("-start_date", "-created_at"))
        return Response({k: [self.row(a) for a in rows if a.status == s]
                         for k, s in (("current", "active"), ("up_next", "up_next"), ("history", "ended"))})

    def create(self, request, client_pk=None):
        self._check_write(request)
        client = self._client()
        plan = MealPlan.objects.filter(id=request.data.get("plan"), is_master=True).first()
        start = parse_date(str(request.data.get("start_date") or ""))
        a = services.assign_plan_to_client(client, plan, actor=request.user, start_date=start,
                                           notify_client=request.data.get("notify", True) is not False)
        return Response(self.row(a), status=status.HTTP_201_CREATED)

    @action(detail=True, methods=["post"])
    def end(self, request, client_pk=None, pk=None):
        self._check_write(request)
        a = get_object_or_404(MealPlanAssignment.objects.select_related("plan", "client"), id=pk,
                              client=self._client(), status__in=["active", "up_next"])
        if a.status == "up_next":  # not started yet: nothing to keep in history
            a.delete()
            return Response(status=status.HTTP_204_NO_CONTENT)
        services.end_client_plan(a, actor=request.user)
        return Response(self.row(a))

    def _mine(self, pk):
        return get_object_or_404(MealPlanAssignment.objects.select_related("plan", "custom_plan", "client"), id=pk,
                                 client=self._client(), status__in=["active", "up_next"])

    def _meals(self, a):
        plan = (MealPlan.all_objects.filter(id=a.followed.id)
                .prefetch_related("meals__options__items__food__units", "meals__options__items__unit",
                                  "meals__options__items__food__default_unit",
                                  "meals__options__items__origin__food", "meals__options__items__origin__unit").get())
        data = MealPlanDetailSerializer(plan, context={"copy": a.custom_plan_id is not None}).data
        return {**data, "id": a.plan_id, "copy": a.custom_plan_id,
                "custom": a.custom_plan_id is not None,
                "own_days": sorted({m.weekday for m in plan.meals.all() if m.weekday is not None})}

    @extend_schema(request=ClientMealDaySerializer)
    @action(detail=True, methods=["get", "put"])
    def meals(self, request, client_pk=None, pk=None):
        """GET: the meals the client follows (their copy, else the master), each with `weekday` (null = every
        day). PUT {weekday, every_day, meals}: Edit for X → Save. Makes the client's own copy on the first save;
        the master is not changed."""
        a = self._mine(pk)
        if request.method == "PUT":
            self._check_write(request)
            s = ClientMealDaySerializer(data=request.data)
            s.is_valid(raise_exception=True)
            d = s.validated_data
            services.save_client_day(a, weekday=d["weekday"], every_day=d["every_day"], meals_data=d["meals"],
                                     actor=request.user)
            a.refresh_from_db()
        return Response(self._meals(a))

    @action(detail=True, methods=["post"], url_path="reset")
    def reset(self, request, client_pk=None, pk=None):
        """Reset to master: drops the client's copy (and the old version note)."""
        self._check_write(request)
        a = self._mine(pk)
        services.reset_client_copy(a, actor=request.user)
        a.refresh_from_db()
        return Response(self.row(a))


class FoodPickerView(APIView):
    """Builder → Add food: team foods first, grouped."""

    permission_classes = [IsStaff]

    def get(self, request):
        qs = Food.objects.filter(owner_client__isnull=True).prefetch_related("units").select_related("default_unit")
        q = request.query_params.get("search")
        if q:
            qs = qs.filter(name__icontains=q)
        g = request.query_params.get("group")
        if g in FOOD_GROUPS:
            qs = qs.filter(group=g)
        qs = qs.order_by("source", "name")[:200]
        return Response(FoodPickSerializer(qs, many=True).data)


# ---------------------------------------------------------------- client food (staff view)
class ClientFoodLogView(APIView):
    """Client profile → Logs → Meals: one day (`?date=`), or one page of days (`?range=&page=`)."""

    permission_classes = [IsStaff, HasTrainerPermission]
    required_permission = "nutrition.food_logs"

    def get(self, request, client_pk):
        client = _staff_or_404(request.user, client_pk)
        day = parse_date(request.query_params.get("date") or "")
        if day:
            return Response({**services.day_view(client, day, request), "edits": services.meal_edits(client, day)})
        return Response(services.staff_food_log(client, request.query_params))


# ---------------------------------------------------------------- client app
class MyFoodView(APIView):
    """Food tab (combined meal plan + nutrition): GET ?date=YYYY-MM-DD."""

    permission_classes = [IsClient]

    def get(self, request):
        day = parse_date(request.query_params.get("date") or "") or timezone.localdate()
        return Response(services.day_view(request.user, day, request))


class MyMealActionView(APIView):
    """POST /me/food/meals/<meal_id>/<op>/  op = eat | unlog | skip | unskip | portions | swap | option"""

    permission_classes = [IsClient]

    def post(self, request, meal_id, op):
        mp = services._active_plan(request.user, timezone.localdate())
        if mp is None:
            raise serializers.ValidationError("You don't have a meal plan yet.")
        meal = get_object_or_404(Meal, id=meal_id, plan=mp.followed)
        day = sync_day(request.data.get("date"))
        today = timezone.localdate()
        if op in ("portions", "swap", "option") and day < today - timedelta(days=1):
            raise serializers.ValidationError("Swaps and portions only apply to today.")
        plan = mp.followed
        if op == "eat":
            # optional: pictures of the meal as data URLs (works offline); `photos` (up to 4, Probid 2026-10-31) or one `photo`
            pics = [p for p in (request.data.get("photos") or [request.data.get("photo")]) if p]
            if len(pics) > MealDayState.MAX_PHOTOS:
                raise serializers.ValidationError({"photos": [f"A meal can have up to {MealDayState.MAX_PHOTOS} photos."]})
            st = services.mark_eaten(request.user, meal, day,
                                     photo=data_url_file(pics[0], f"meal-{meal.id}") if pics else None)
            for p in pics[1:]:
                services.add_meal_photo(st, data_url_file(p, f"meal-{meal.id}"))
            _log_meal(request.user, meal, day, f"logged {meal.name.lower()}")
        elif op in ("unlog", "unskip"):
            was = MealDayState.objects.filter(client=request.user, date=day, meal=meal).values_list(
                "status", flat=True).first()
            services.unmark(request.user, meal, day)
            if was in ("logged", "skipped"):
                services.meal_edit(request.user, day, meal.name, f"undid {meal.name.lower()}", meal.name,
                                   "Logged" if was == "logged" else "Skipped", "Not logged")
        elif op in ("photo", "photo_add"):
            # photo: change the meal's picture (all of them) or null to remove them; photo_add: one more (up to 4).
            st = MealDayState.objects.filter(client=request.user, date=day, meal=meal,
                                             status=MealDayState.Status.LOGGED).first()
            if st is None:
                raise serializers.ValidationError("Mark the meal as eaten first.")
            photo = request.data.get("photo")
            if op == "photo":
                services.remove_meal_photos(st)
                st.save(update_fields=["photo", "updated_at"])
            if photo:
                services.add_meal_photo(st, data_url_file(photo, f"meal-{meal.id}"))
            elif op == "photo_add":
                raise serializers.ValidationError({"photo": ["Add a photo."]})
        elif op == "item":
            # One planned food: {"item": id, "action": "eat" | "skip" | "reset"}.
            item = get_object_or_404(MealItem, id=request.data.get("item"), option__meal=meal)
            before = MealDayState.objects.filter(client=request.user, date=day, meal=meal).values_list(
                "status", flat=True).first()
            st = services.item_action(request.user, meal, day, item, request.data.get("action"))
            if st.status == "logged" and before != "logged":
                _log_meal(request.user, meal, day, f"logged {meal.name.lower()}")
        elif op == "skip":
            services.skip(request.user, meal, day)
            activity_log(f"skipped {meal.name.lower()}", "meal", actor=request.user, client=request.user,
                         target_label=meal.name)
        elif op == "portions":
            st, _ = MealDayState.objects.get_or_create(client=request.user, date=day, meal=meal)
            old_grams = _portion_grams(meal, st)
            portions = request.data.get("portions") or {}
            valid = set(MealItem.objects.filter(option__meal=meal).values_list("id", flat=True))
            clean = {}
            for k, v in portions.items():
                try:
                    if int(k) in valid and 0 < float(v) <= 5000:
                        clean[str(int(k))] = float(v)
                except (TypeError, ValueError):
                    continue
            # A swapped food is shown in grams: its portion is the swap's grams, not the planned food's units.
            # Left out = back to the planned amount (Set to default), like portions.
            for k, sw in list(st.swaps.items()):
                if k in clean:
                    st.swaps[k] = {**sw, "grams": round(clean.pop(k), 1)}
                elif sw.get("planned"):
                    st.swaps[k] = {**sw, "grams": sw["planned"]}
            st.portions = clean
            st.save(update_fields=["portions", "swaps", "updated_at"])
            services.rewrite_eaten(request.user, meal, day, st)  # eaten foods follow the new portions
            new_grams = _portion_grams(meal, st)
            for k, (name, g) in new_grams.items():  # one audit row per food whose amount changed (M73)
                was = old_grams.get(k, (name, None))[1]
                if was is not None and abs(was - g) >= 0.5:
                    services.meal_edit(request.user, day, meal.name, f"changed a portion at {meal.name.lower()}",
                                       name, f"{was:g} g", f"{g:g} g")
        elif op == "swap":
            if not plan.allow_swaps:
                raise PermissionDenied("Your plan does not allow swaps. Tell your coach in your check-in.")
            item = get_object_or_404(MealItem, id=request.data.get("item"), option__meal=meal)
            st, _ = MealDayState.objects.get_or_create(client=request.user, date=day, meal=meal)
            alt_id = request.data.get("food")
            if alt_id in (None, "", str(item.food_id)):
                st.swaps.pop(str(item.id), None)
            else:
                alt = get_object_or_404(Food, id=alt_id)
                # the item's own swaps (a client's copy has its own), else the food's library swaps
                own = next((r for r in swaps.item_swaps(item) if str(r.get("food")) == str(alt.id)), None)
                if own is None and not plan.allow_search_any:
                    raise PermissionDenied("Pick one of the approved swaps.")
                eaten = services._grams(item, st.portions.get(str(item.id)))
                grams = same_kcal_grams(item.food, eaten, alt)
                # planned: the swap's amount for the portion the coach assigned (Set to default goes back to it)
                planned = same_kcal_grams(item.food, item.grams, alt)
                if own is not None:  # the coach's amount, scaled to today's portion
                    unit = FoodUnit.objects.filter(id=own.get("unit"), food=alt).first() if own.get("unit") else None
                    g = Decimal(str(own.get("quantity") or 1)) * (unit.grams if unit else Decimal(1))
                    grams = round(float(g * eaten / item.grams)) if item.grams else round(float(g))
                    planned = round(float(g))
                st.swaps[str(item.id)] = {"food": str(alt.id), "grams": grams, "planned": planned}
                st.portions.pop(str(item.id), None)  # today's portion is now in the swap's grams
                services.meal_edit(request.user, day, meal.name, f"swapped a food at {meal.name.lower()}", meal.name,
                                   item.food.name, f"{alt.name} {grams:g} g" if grams else alt.name)
            st.save(update_fields=["swaps", "portions", "updated_at"])
            services.rewrite_eaten(request.user, meal, day, st)
        elif op == "option":
            if not plan.allow_switch_options:
                raise PermissionDenied("Your plan does not allow switching options.")
            opt = get_object_or_404(meal.options, id=request.data.get("option"))
            st, _ = MealDayState.objects.get_or_create(client=request.user, date=day, meal=meal)
            if st.option_id and st.option_id != opt.id:
                services.meal_edit(request.user, day, meal.name, f"switched the option at {meal.name.lower()}",
                                   meal.name, _option_name(st.option), _option_name(opt))
            st.option = opt
            st.portions, st.swaps = {}, {}
            st.save()
        else:
            raise serializers.ValidationError("Unknown action.")
        return Response(services.day_view(request.user, day, request))


def _portion_grams(meal, st):
    """{item id: (food name, grams today)} of the meal's chosen option: today's portion or swap, else the plan."""
    opt = st.option or meal.options.order_by("order", "id").first()
    if opt is None:
        return {}
    out = {}
    for it in opt.items.select_related("food", "unit"):
        k = str(it.id)
        sw = st.swaps.get(k)
        if sw:
            food = Food.objects.filter(id=sw.get("food")).values_list("name", flat=True).first() or it.food.name
            out[k] = (food, float(sw.get("grams") or 0))
        else:
            out[k] = (it.food.name, float(services._grams(it, st.portions.get(k))))
    return out


def _option_name(opt):
    return (getattr(opt, "name", "") or f"Option {getattr(opt, 'order', 0) + 1}") if opt else ""


def _log_meal(client, meal, day, verb):
    """Client profile → Activity: "Riya logged lunch · Paneer bowl, 480 kcal"."""
    rows = list(FoodLogEntry.objects.filter(client=client, date=day, meal=meal).values_list("name", "kcal"))
    note = ", ".join(n for n, _ in rows[:3]) + (f" +{len(rows) - 3}" if len(rows) > 3 else "")
    kcal = show_kcal(sum(float(k) for _, k in rows))
    activity_log(verb, "meal", actor=client, client=client, target_label=meal.name,
                 meta={"note": ", ".join(x for x in (note, f"{kcal} kcal" if rows else "") if x)})


class MySwapOptionsView(APIView):
    """Swap sheet for one planned food: approved swaps with match % and matched grams."""

    permission_classes = [IsClient]

    def get(self, request, item_id):
        mp = services._active_plan(request.user, timezone.localdate())
        item = get_object_or_404(MealItem.objects.select_related("food", "unit"), id=item_id,
                                 option__meal__plan=mp.followed if mp else None)
        grams = services._grams(item)
        # the item's own swaps (a client's copy has its own), else the food's library swaps
        rows = [{**r["food_detail"], "match": r["match"], "grams": r["grams"], "quantity": r["quantity"],
                 "unit_name": r["unit_name"], "amount": r["amount"]} for r in swaps.resolve(item)]
        # the amount in the unit the coach gave (1 cup), not the first unit the grams happen to fit (8 tbsp)
        return Response({"planned": {**FoodPickSerializer(item.food).data, "grams": float(grams),
                                     "amount": swaps.portion_label(item.quantity, item.unit)},
                         "options": sorted(rows, key=lambda r: -r["match"]),
                         "can_search_any": mp.followed.allow_search_any})


class MyFoodLogViewSet(mixins.CreateModelMixin, mixins.DestroyModelMixin, viewsets.GenericViewSet):
    permission_classes = [IsClient]
    serializer_class = FoodLogSerializer

    def get_queryset(self):
        return FoodLogEntry.objects.filter(client=self.request.user)

    @extend_schema(request=LogFoodSerializer)
    def create(self, request):
        s = LogFoodSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = s.validated_data
        food = d.get("food")
        if food and food.owner_client_id and food.owner_client_id != request.user.id:
            raise PermissionDenied("That food is not yours.")
        name = d.pop("unit_name", "")
        if food and not d.get("unit") and name and name != "g":  # Undo of a deleted entry sends the unit by name
            d["unit"] = food.units.filter(name=name).first()
        day = sync_day(request.data.get("date"))
        replaces = d.pop("replaces", None)
        if replaces:
            e = services.replace_food(request.user, day=day, item_id=replaces, **d)
        else:
            e = services.log_food(request.user, day=day, **{k: v for k, v in d.items()})
        if request.data.get("logged_at"):
            e.logged_at = sync_time(request.data["logged_at"])
            e.save(update_fields=["logged_at"])
        activity_log(f"logged a food at {e.meal_name.lower()}" if e.meal_name else "logged a food", "meal",
                     actor=request.user, client=request.user, target_label=e.name,
                     meta={"note": f"{e.name}, {show_kcal(e.kcal)} kcal" + (" · off plan" if e.source == "off_plan" else "")})
        return Response(FoodLogSerializer(e).data, status=201)

    def partial_update(self, request, pk=None):
        """Edit portion on a food added outside the plan: a new amount in its own unit; the numbers scale with it
        (from what was logged, never the food's default). Planned foods change through the meal's portions."""
        e = get_object_or_404(self.get_queryset(), pk=pk)
        if e.date < timezone.localdate() - timedelta(days=1):
            raise serializers.ValidationError("You can only change today's log.")
        if e.meal_item_id and e.source == FoodLogEntry.Source.PLAN:
            raise serializers.ValidationError("Change a planned food with Edit portions.")
        try:
            q = Decimal(str(request.data.get("quantity")))
        except (ArithmeticError, ValueError, TypeError):
            q = Decimal(0)
        if not q.is_finite() or q <= 0 or q > 5000:
            raise serializers.ValidationError({"quantity": "Enter an amount above 0."})
        old = Decimal(str(e.quantity or 1))
        f = q / old
        e.quantity = q
        for k in ("grams", "kcal", "protein", "carbs", "fat"):
            if getattr(e, k) is not None:
                setattr(e, k, Decimal(str(getattr(e, k))) * f)
        e.save(update_fields=["quantity", "grams", "kcal", "protein", "carbs", "fat"])
        if old != q:
            services.meal_edit(request.user, e.date, e.meal_name, "changed a food portion", e.name,
                               services.amount_text(old, e.unit_name), services.amount_text(q, e.unit_name))
        return Response(FoodLogSerializer(e).data)

    def destroy(self, request, pk=None):
        e = get_object_or_404(self.get_queryset(), pk=pk)
        if e.date < timezone.localdate() - timedelta(days=1):
            raise serializers.ValidationError("You can only change today's log.")
        data = FoodLogSerializer(e).data
        services.meal_edit(request.user, e.date, e.meal_name, "removed a food", e.name,
                           f"{services.amount_text(e.quantity, e.unit_name)}, {show_kcal(e.kcal)} kcal", "Removed")
        if e.meal_item_id and e.meal_id and e.source == FoodLogEntry.Source.PLAN:
            services.forget_item(request.user, e)  # that planned food is "not logged yet" again
        else:
            e.delete()
        return Response(data)

    @action(detail=False, methods=["post"], url_path="copy-yesterday")
    def copy_yesterday(self, request):
        new, meals = services.copy_yesterday(request.user)
        return Response({"copied": len(new), "ids": [str(e.id) for e in new], "meals": meals})

    @action(detail=False, methods=["post"], url_path="undo-copy")
    def undo_copy(self, request):
        """Undo on the "Copied N foods from yesterday" toast."""
        ids = [i for i in (request.data.get("ids") or []) if isinstance(i, str)][:500]
        meals = [m for m in (request.data.get("meals") or []) if isinstance(m, int)][:50]
        return Response({"removed": services.undo_copy(request.user, ids, meals)})

    @action(detail=False, methods=["post"])
    def water(self, request):
        """{"ml": ±n} adds to the day's water; {"total": n} sets it (the water sheet's typed value)."""
        day = sync_day(request.data.get("date"))
        if day < timezone.localdate() - timedelta(days=1):  # like meals: today and yesterday only (Probid 2026-11-03)
            raise serializers.ValidationError("You can log water for today and yesterday only.")
        if services.water_habit(request.user, day) is None:
            raise serializers.ValidationError("Water habit is not assigned to you yet.")
        total = request.data.get("total")
        try:
            ml = int(request.data.get("ml", 250)) if total is None else 0
            total = None if total is None else int(total)
        except (TypeError, ValueError):
            raise serializers.ValidationError({"ml": ["Send a number of ml."]})
        if abs(ml) > 2000:
            raise serializers.ValidationError({"ml": ["Up to 2 L at a time."]})
        if total is not None and not 0 <= total <= 10000:
            raise serializers.ValidationError({"total": ["Between 0 and 10 L."]})
        w = services.add_water(request.user, ml, day=day, total=total)
        return Response({"ml": w.ml})

    @action(detail=False, methods=["get"], url_path="water-history")
    def water_history(self, request):
        """Water card → History: this week and the weeks before (?weeks=, up to 12)."""
        try:
            weeks = max(1, min(12, int(request.query_params.get("weeks", 4))))
        except ValueError:
            weeks = 4
        return Response(services.water_history(request.user, weeks))


class MyFoodSearchViewSet(mixins.ListModelMixin, mixins.CreateModelMixin, viewsets.GenericViewSet):
    """Log food: search team foods + 'My foods'; create a custom food (saved to My foods)."""

    permission_classes = [IsClient]
    search_fields = ["name", "brand"]

    def get_serializer_class(self):
        return FoodSerializer if self.action == "create" else FoodPickSerializer

    def get_queryset(self):
        qs = Food.objects.filter(Q(owner_client__isnull=True) | Q(owner_client=self.request.user)) \
            .prefetch_related("units").select_related("default_unit")
        g = self.request.query_params.get("group")
        if g == "mine":
            qs = qs.filter(owner_client=self.request.user)
        elif g in FOOD_GROUPS:
            qs = qs.filter(group=g)
        return qs.order_by("-owner_client", "source", "name")

    @action(detail=False)
    def recent(self, request):
        ids = []
        for fid in (FoodLogEntry.objects.filter(client=request.user, food__isnull=False)
                    .order_by("-logged_at").values_list("food_id", flat=True)[:100]):
            if fid not in ids:
                ids.append(fid)
            if len(ids) == 10:
                break
        foods = {f.id: f for f in self.get_queryset().filter(id__in=ids)}
        return Response(FoodPickSerializer([foods[i] for i in ids if i in foods], many=True).data)

    def create(self, request, *args, **kwargs):
        if "serving" not in request.data:
            return super().create(request, *args, **kwargs)
        # "Create custom food" on Log food: name, a serving ("1 katori") and its calories and macros.
        s = CustomFoodSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = s.validated_data
        grams = max(Decimal(100), d["protein"] + d["carbs"] + d["fat"])  # one serving, sized so per-100 g stays valid
        f = Decimal(100) / grams
        food = Food.objects.create(name=d["name"], group="other", diet=Diet.VEG, source=Food.Source.CLIENT,
                                   owner_client=request.user, created_by=request.user, kcal=d["kcal"] * f,
                                   protein=d["protein"] * f, carbs=d["carbs"] * f, fat=d["fat"] * f,
                                   default_quantity=1)
        unit = FoodUnit.objects.create(food=food, name=d["serving"], grams=grams)
        food.default_unit = unit
        food.save(update_fields=["default_unit"])
        return Response(FoodPickSerializer(food).data, status=201)

    def perform_create(self, serializer):
        serializer.save(source=Food.Source.CLIENT, owner_client=self.request.user, created_by=self.request.user)

    # My foods → press a food → Delete (Probid 2026-11-04). Only the client's own foods; it is hidden, not removed,
    # so Undo brings it back, and food-log entries keep their own copy (name, kcal, macros), so past days stay.
    def destroy(self, request, pk=None):
        food = get_object_or_404(Food.objects.filter(owner_client=request.user), pk=pk)
        food.soft_delete()
        return Response(status=204)

    @action(detail=True, methods=["post"])
    def restore(self, request, pk=None):
        food = get_object_or_404(Food.all_objects.filter(owner_client=request.user, deleted_at__isnull=False), pk=pk)
        food.restore()
        return Response(FoodPickSerializer(food).data)
