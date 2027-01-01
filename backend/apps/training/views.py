from datetime import timedelta

from django.core.cache import cache
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.db.models import Count, Prefetch, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_date, parse_datetime
from drf_spectacular.utils import extend_schema
from rest_framework import mixins, serializers, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.activity.services import log as activity_log
from apps.clients.services import get_visible_client, visible_clients
from apps.common.exceptions import Conflict
from apps.common.mixins import SoftDeleteViewMixin
from apps.common.permissions import HasTrainerPermission, IsClient, IsStaff
from apps.notifications.services import notify

from . import services
from .services import can_edit_program
from .models import (
    AssignmentStatus,
    ClientExercisePref,
    Exercise,
    FocusMetric,
    Program,
    ProgramAssignment,
    ProgramDay,
    ProgramExercise,
    SetLog,
    WorkoutLog,
)
from .serializers import (
    EditWorkoutSerializer,
    PastWorkoutSerializer,
    AssignmentSerializer,
    AssignSerializer,
    ExerciseMiniSerializer,
    ExerciseSerializer,
    FeedbackSerializer,
    exercise_perm,
    FinishSerializer,
    ProgramCardSerializer,
    ProgramCreateSerializer,
    ProgramDetailSerializer,
    ProgramExerciseSerializer,
    SetLogSerializer,
    SkipSerializer,
    StateSerializer,
    StructureSerializer,
    WorkoutLogSerializer,
    WorkoutRowSerializer,
    facet_counts,
)


def _multi(params, key):
    raw = params.getlist(key) or []
    out = []
    for r in raw:
        out.extend([x for x in r.split(",") if x])
    return out


# ---------------------------------------------------------------- exercises
class ExerciseViewSet(SoftDeleteViewMixin, viewsets.ModelViewSet):
    serializer_class = ExerciseSerializer
    permission_classes = [IsStaff, HasTrainerPermission]
    required_permissions = {"create": "training.custom_exercises", "partial_update": "training.custom_exercises",
                            "update": "training.custom_exercises", "destroy": "training.custom_exercises",
                            "duplicate": "training.custom_exercises", "restore": "training.custom_exercises",
                            "cover": "training.custom_exercises"}
    search_fields = ["name", "primary_muscle"]
    ordering_fields = ["name", "created_at", "updated_at", "n_programs"]
    ordering = ["name"]

    def get_queryset(self):
        qs = Exercise.objects.select_related("video").annotate(
            n_programs=Count("program_uses__day__week__program", distinct=True,
                             filter=Q(program_uses__day__week__program__is_master=True,
                                      program_uses__day__week__program__deleted_at__isnull=True)))
        return qs

    def filter_queryset(self, qs):
        qs = super().filter_queryset(qs)
        if self.action != "list":
            return qs
        return self._apply_facets(qs, self.request.query_params)

    @staticmethod
    def _apply_facets(qs, p, skip=None):
        if skip != "muscle" and _multi(p, "muscle"):
            qs = qs.filter(muscle_group__in=_multi(p, "muscle"))
        if skip != "equipment" and _multi(p, "equipment"):
            qs = qs.filter(equipment__in=_multi(p, "equipment"))
        if skip != "level" and _multi(p, "level"):
            qs = qs.filter(level__in=_multi(p, "level"))
        src = _multi(p, "source")
        if skip != "source" and src and len(src) == 1:
            qs = qs.filter(is_builtin=src[0] == "builtin")
        return qs

    @action(detail=False)
    def facets(self, request):
        """Filter panel counts + the page sub-line ('28 built-in · 0 custom by your team')."""
        base = Exercise.objects.all()
        q = request.query_params.get("search")
        if q:
            base = base.filter(name__icontains=q)
        data = facet_counts(base)
        data["builtin"] = Exercise.objects.filter(is_builtin=True).count()
        data["custom"] = Exercise.objects.filter(is_builtin=False).count()
        data["can"] = {"create": exercise_perm(request.user)}
        return Response(data)

    @action(detail=True, methods=["post", "delete"], url_path="cover")
    def cover(self, request, pk=None):
        """'Upload image' cover: POST multipart `file` (JPG / PNG, up to 5 MB) or DELETE to go back to the video frame."""
        ex = self.get_object()
        if ex.is_builtin:
            raise PermissionDenied("Built-in exercises can't be edited. Use Duplicate to edit.")
        if request.method == "DELETE":
            if ex.cover_image:
                ex.cover_image.delete(save=False)
            ex.cover_image = None
            ex.save(update_fields=["cover_image", "updated_at"])
            return Response(ExerciseSerializer(ex, context={"request": request}).data)
        f = request.FILES.get("file")
        err = None
        if f is None:
            err = "Pick an image."
        elif f.size > 5 * 1024 * 1024:
            err = "The image is bigger than 5 MB."
        elif (f.name or "").rsplit(".", 1)[-1].lower() not in ("jpg", "jpeg", "png"):
            err = "Use a JPG or PNG image."
        if err:
            return Response({"error": {"code": "invalid", "message": err, "fields": {"file": [err]}}}, status=400)
        from PIL import Image, UnidentifiedImageError

        try:
            Image.open(f).verify()
            f.seek(0)
        except (UnidentifiedImageError, OSError):
            msg = "This file is not an image."
            return Response({"error": {"code": "invalid", "message": msg, "fields": {"file": [msg]}}}, status=400)
        if ex.cover_image:
            ex.cover_image.delete(save=False)
        ex.cover_image.save(f.name, f, save=False)
        ex.save(update_fields=["cover_image", "updated_at"])
        return Response(ExerciseSerializer(ex, context={"request": request}).data)

    @action(detail=False, url_path="frames")
    def frames(self, request):
        """Cover frames to pick from: `?video=<content library id>` (stills grabbed from the upload) or `?url=<YouTube
        link>` (YouTube's own stills). → {frames: [{key, at, label, url}]} (D-42)."""
        from apps.content.library import youtube_id
        from apps.content.models import ContentItem

        from .frames import video_frames, youtube_frames

        vid_id = request.query_params.get("video")
        if vid_id:
            item = ContentItem.objects.filter(id=vid_id, kind="video").first() if _is_uuid(vid_id) else None
            if item is None:
                return Response({"error": {"code": "not_found", "message": "That video is not in the library.",
                                           "fields": {}}}, status=404)
            if not item.file:
                yid = youtube_id(item.youtube_url)
                return Response({"frames": youtube_frames(yid) if yid else []})
            return Response({"frames": video_frames(item, request)})
        yid = youtube_id((request.query_params.get("url") or "").strip())
        if not yid:
            return Response({"error": {"code": "invalid", "message": "Paste a YouTube link.",
                                       "fields": {"url": ["Paste a YouTube link."]}}}, status=400)
        return Response({"frames": youtube_frames(yid)})

    @action(detail=False, url_path="youtube-info")
    def youtube_info(self, request):
        """Title and channel of a YouTube link for the 'YouTube link' preview (YouTube oEmbed; blank when offline)."""
        from apps.content.library import youtube_id

        url = (request.query_params.get("url") or "").strip()
        vid = youtube_id(url)
        if not vid:
            return Response({"error": {"code": "invalid", "message": "Paste a YouTube link.",
                                       "fields": {"url": ["Paste a YouTube link."]}}}, status=400)
        key = f"yt-info:{vid}"
        data = cache.get(key)
        if data is None:
            import json
            import urllib.parse
            import urllib.request

            data = {"title": "", "author": ""}
            try:
                q = urllib.parse.urlencode({"url": f"https://www.youtube.com/watch?v={vid}", "format": "json"})
                with urllib.request.urlopen(f"https://www.youtube.com/oembed?{q}", timeout=3) as r:  # noqa: S310
                    j = json.loads(r.read().decode("utf-8"))
                data = {"title": str(j.get("title", ""))[:200], "author": str(j.get("author_name", ""))[:120]}
                cache.set(key, data, 24 * 3600)
            except Exception:  # noqa: BLE001 — offline / private video: the preview shows the link only
                pass
        return Response({"id": vid, "thumb": f"https://img.youtube.com/vi/{vid}/mqdefault.jpg", **data})

    def perform_create(self, serializer):
        ex = serializer.save(created_by=self.request.user, is_builtin=False)
        activity_log("added an exercise", "plan", actor=self.request.user, target=ex, target_label=ex.name)

    def perform_destroy(self, instance):
        if instance.is_builtin:
            raise PermissionDenied("Built-in exercises can't be deleted.")
        instance.soft_delete()

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        """'Duplicate to edit': an editable copy of a built-in exercise."""
        src = self.get_object()
        fields = {f.name: getattr(src, f.name) for f in Exercise._meta.concrete_fields
                  if f.name not in ("id", "created_at", "updated_at", "deleted_at", "is_builtin", "duplicated_from",
                                    "created_by", "name")}
        fields["video_id"] = fields.pop("video").id if fields.get("video") else None
        ex = Exercise.objects.create(name=f"{src.name} (copy)"[:120], duplicated_from=src, is_builtin=False,
                                     created_by=request.user, **fields)
        return Response(ExerciseSerializer(ex, context={"request": request}).data, status=status.HTTP_201_CREATED)

    @action(detail=True, url_path="used-in")
    def used_in(self, request, pk=None):
        """'Used in N programs': program, day name, workouts logged, clients."""
        ex = self.get_object()
        rows = (ProgramExercise.objects.filter(exercise=ex, day__week__program__is_master=True,
                                               day__week__program__deleted_at__isnull=True)
                .select_related("day__week__program"))
        progs = {}
        for pe in rows:
            p = pe.day.week.program
            item = progs.setdefault(p.id, {"id": str(p.id), "name": p.name, "days": set(), "weekdays": set()})
            item["weekdays"].add(pe.day.weekday)
            if pe.day.name:
                item["days"].add(pe.day.name)
        out = []
        for pid, item in progs.items():
            item["days"] = sorted(item["days"])
            item["weekdays"] = sorted(item["weekdays"])  # Add to program marks these days "Already added"
            # a trainer counts only their own clients (D-39)
            item["clients"] = ProgramAssignment.objects.filter(
                program_id=pid, status="active", client__in=visible_clients(request.user)).count()
            item["workouts"] = SetLog.objects.filter(exercise=ex, workout__assignment__program_id=pid,
                                                     workout__status="completed").values("workout").distinct().count()
            out.append(item)
        return Response(out)


# ---------------------------------------------------------------- programs
class ProgramViewSet(SoftDeleteViewMixin, viewsets.ModelViewSet):
    permission_classes = [IsStaff, HasTrainerPermission]
    search_fields = ["name", "goal_line"]
    ordering = ["-updated_at"]
    http_method_names = ["get", "post", "patch", "put", "delete"]

    def check_permissions(self, request):
        super().check_permissions(request)
        user = request.user
        if user.is_trainer and request.method not in ("GET", "HEAD", "OPTIONS"):
            tp = user.trainer_profile
            needed = {"create": "training.use_templates", "duplicate": "training.use_templates",
                      "assign": "training.programs_edit"}.get(self.action)
            if needed and not tp.has_perm(needed):
                raise PermissionDenied("Your access does not include this. Ask Vimal for more access.")

    def check_object_permissions(self, request, obj):
        """Changing a master plan (rename, days, archive, delete) needs `can_edit_program` (D-39)."""
        super().check_object_permissions(request, obj)
        if request.method not in ("GET", "HEAD", "OPTIONS") and self.action not in ("duplicate", "assign"):
            if not can_edit_program(request.user, obj):
                raise PermissionDenied("Only Vimal or a trainer with \"Edit master templates\" can change this program. "
                                       "Duplicate it to make your own.")

    def get_serializer_context(self):
        return {**super().get_serializer_context(), "request": self.request}

    def _visible_assignments(self):
        """Trainers see only their own clients on the cards and in counts (golden rule)."""
        qs = ProgramAssignment.objects.filter(status="active")
        if self.request.user.is_trainer:
            qs = qs.filter(client__in=visible_clients(self.request.user))
        return qs

    def get_queryset(self):
        qs = Program.objects.filter(is_master=True).select_related("created_by")
        if self.action == "list":
            tab = self.request.query_params.get("tab", "active")
            qs = qs.filter(archived_at__isnull=tab != "archived")
            qs = qs.annotate(n_clients=Count("assignments", filter=Q(assignments__status="active"), distinct=True))
            qs = qs.prefetch_related(Prefetch("program_weeks__days", queryset=ProgramDay.objects.all()))
        elif self.action == "retrieve":
            qs = qs.annotate(n_clients=Count("assignments", filter=Q(assignments__status="active"), distinct=True))
            qs = qs.prefetch_related("program_weeks__days__exercises__exercise")
        return qs

    def get_serializer_class(self):
        if self.action == "create":
            return ProgramCreateSerializer
        if self.action == "retrieve":
            return ProgramDetailSerializer
        return ProgramCardSerializer

    def list(self, request, *args, **kwargs):
        qs = self.filter_queryset(self.get_queryset())
        page = self.paginate_queryset(qs)
        rows = page if page is not None else list(qs)
        ids = [p.id for p in rows]
        previews, counts = {}, {}
        for a in (self._visible_assignments().filter(program_id__in=ids)
                  .select_related("client").order_by("program_id", "-created_at")):
            counts[a.program_id] = counts.get(a.program_id, 0) + 1
            lst = previews.setdefault(a.program_id, [])
            if len(lst) < 3:
                lst.append(a.client)
        week1 = {}
        for d in ProgramDay.objects.filter(week__program_id__in=ids, week__number=1).select_related("week"):
            week1.setdefault(d.week.program_id, {})[d.weekday] = not d.is_rest
        for p in rows:
            p._preview_clients = previews.get(p.id, [])
            p._week1 = week1.get(p.id, {})
            p.n_clients = counts.get(p.id, 0)
        data = ProgramCardSerializer(rows, many=True, context=self.get_serializer_context()).data
        return self.get_paginated_response(data) if page is not None else Response(data)

    @action(detail=False)
    def counts(self, request):
        qs = Program.objects.filter(is_master=True)
        u = request.user
        can = lambda k: u.is_admin or (u.is_trainer and u.trainer_profile.has_perm(k))  # noqa: E731
        return Response({"active": qs.filter(archived_at__isnull=True).count(),
                         "archived": qs.filter(archived_at__isnull=False).count(),
                         # what the page offers this person (D-39): New program / Duplicate, Assign
                         "can": {"create": can("training.use_templates"), "assign": can("training.programs_edit"),
                                 "edit_all": can("training.edit_templates")}})

    def retrieve(self, request, *args, **kwargs):
        p = self.get_object()
        p.n_clients = self._visible_assignments().filter(program=p).count()
        return Response(ProgramDetailSerializer(p, context=self.get_serializer_context()).data)

    def create(self, request, *args, **kwargs):
        s = ProgramCreateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        p = services.new_program(actor=request.user, **s.validated_data)
        activity_log("created a program", "plan", actor=request.user, target=p, target_label=p.name)
        return Response(ProgramDetailSerializer(p, context=self.get_serializer_context()).data,
                        status=status.HTTP_201_CREATED)

    def partial_update(self, request, *args, **kwargs):
        p = self.get_object()
        s = ProgramCreateSerializer(p, data=request.data, partial=True)
        s.is_valid(raise_exception=True)
        old = p.name
        s.save()
        if "name" in s.validated_data and old != p.name:
            activity_log("renamed a program", "plan", actor=request.user, target=p, target_label=p.name,
                         change=(old, p.name))
        return Response(ProgramCardSerializer(p, context=self.get_serializer_context()).data)

    def destroy(self, request, *args, **kwargs):
        p = self.get_object()
        ended = list(ProgramAssignment.objects.filter(program=p, status__in=["active", "up_next"])
                     .values_list("id", "status"))
        n = sum(1 for _, st in ended if st == "active")
        with transaction.atomic():
            p.soft_delete()
            ProgramAssignment.objects.filter(id__in=[i for i, _ in ended]).update(
                status=AssignmentStatus.ENDED, end_date=timezone.localdate())
        # Undo (restore) puts these clients back on the plan.
        cache.set(f"program-unassigned:{p.id}", [(str(i), st) for i, st in ended], 60 * 60)
        activity_log("deleted a program", "plan", actor=request.user, target=p, target_label=p.name,
                     meta={"unassigned": n})
        return Response(status=status.HTTP_204_NO_CONTENT)

    @action(detail=True, methods=["post"])
    def restore(self, request, pk=None):
        """The delete toast's Undo: the program comes back and the clients it was taken from follow it again."""
        p = Program.all_objects.filter(pk=pk, is_master=True, deleted_at__isnull=False).first()
        if p is None:
            return Response({"error": {"code": "not_found", "message": "Nothing to restore."}}, status=404)
        self.check_object_permissions(request, p)
        ended = cache.get(f"program-unassigned:{p.id}") or []
        with transaction.atomic():
            p.restore()
            for aid, st in ended:
                ProgramAssignment.objects.filter(id=aid, program=p, status=AssignmentStatus.ENDED).update(
                    status=st, end_date=None)
        cache.delete(f"program-unassigned:{p.id}")
        p.n_clients = self._visible_assignments().filter(program=p).count()
        return Response(ProgramCardSerializer(p, context=self.get_serializer_context()).data)

    @action(detail=True, url_path="delete-preview")
    def delete_preview(self, request, pk=None):
        p = self.get_object()
        return Response({"clients": ProgramAssignment.objects.filter(program=p, status="active").count()})

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        p = services.duplicate_program(self.get_object(), actor=request.user)
        return Response(ProgramCardSerializer(p, context=self.get_serializer_context()).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=["post"])
    def archive(self, request, pk=None):
        p = self.get_object()
        p.archived_at = timezone.now()
        p.save(update_fields=["archived_at", "updated_at"])
        activity_log("archived a program", "plan", actor=request.user, target=p, target_label=p.name)
        return Response(ProgramCardSerializer(p, context=self.get_serializer_context()).data)

    @action(detail=True, methods=["post"])
    def unarchive(self, request, pk=None):
        p = self.get_object()
        p.archived_at = None
        p.save(update_fields=["archived_at", "updated_at"])
        return Response(ProgramCardSerializer(p, context=self.get_serializer_context()).data)

    @extend_schema(request=StructureSerializer)
    @action(detail=True, methods=["put"])
    def structure(self, request, pk=None):
        p = self.get_object()
        s = StructureSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        services.sync_structure(p, s.validated_data["weeks"])
        services.tell_plan_changed(p, actor=request.user)
        p = Program.objects.prefetch_related("program_weeks__days__exercises__exercise").get(id=p.id)
        return Response(ProgramDetailSerializer(p, context=self.get_serializer_context()).data)

    @action(detail=True, methods=["post"], url_path="copy-week")
    def copy_week(self, request, pk=None):
        p = self.get_object()
        try:
            n = int(request.data.get("week"))
        except (TypeError, ValueError):
            raise serializers.ValidationError({"week": ["Pick a week."]})
        if not p.program_weeks.filter(number=n).exists():
            raise serializers.ValidationError({"week": ["No such week."]})
        services.copy_week(p, n)
        p = Program.objects.prefetch_related("program_weeks__days__exercises__exercise").get(id=p.id)
        return Response(ProgramDetailSerializer(p, context=self.get_serializer_context()).data)

    @action(detail=True, methods=["post"], url_path="add-exercise")
    def add_exercise(self, request, pk=None):
        """Exercise page → Add to program: {exercise, weekday} adds it to that day in every week."""
        p = self.get_object()
        ex = Exercise.objects.filter(id=request.data.get("exercise")).first() if request.data.get("exercise") else None
        if ex is None:
            raise serializers.ValidationError({"exercise": ["Pick an exercise."]})
        try:
            wd = int(request.data.get("weekday"))
        except (TypeError, ValueError):
            wd = -1
        if not p.program_weeks.filter(days__weekday=wd, days__is_rest=False).exists():
            raise serializers.ValidationError({"weekday": ["Pick a workout day."]})
        n = services.add_exercise_to_day(p, ex, wd)
        if n == 0:
            raise serializers.ValidationError({"weekday": [f"{ex.name} is already on this day in every week."]})
        return Response({"weeks": n, "program": str(p.id), "name": p.name})

    @action(detail=True)
    def clients(self, request, pk=None):
        """Clients drawer: who follows this program, Master or Custom."""
        p = self.get_object()
        rows = (ProgramAssignment.objects.filter(program=p, status="active")
                .select_related("client", "client__client_profile__trainer"))
        visible = set(visible_clients(request.user).values_list("id", flat=True))
        return Response([{**AssignmentSerializer(a).data,
                          "goal": a.client.client_profile.get_goal_display(),
                          "trainer": a.client.client_profile.trainer.full_name
                          if a.client.client_profile.trainer else None}
                         for a in rows if a.client_id in visible])

    @extend_schema(request=AssignSerializer)
    @action(detail=True, methods=["post"])
    def assign(self, request, pk=None):
        """Assign drawer save: the followers become exactly the ticked clients."""
        p = self.get_object()
        s = AssignSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        if p.archived_at:
            raise serializers.ValidationError("Restore the program before assigning it.")
        added, removed = services.set_program_clients(p, s.validated_data["clients"], actor=request.user)
        return Response({"added": added, "removed": removed})

    @action(detail=False, url_path="assign-options")
    def assign_options(self, request):
        """Assign drawer list: every visible client with goal, trainer and current program."""
        current = {a.client_id: a.effective_program.name for a in
                   ProgramAssignment.objects.filter(status="active").select_related("program", "custom_program")}
        rows = visible_clients(request.user).filter(status__in=["active", "paused"]).select_related(
            "client_profile__trainer")
        return Response([{"id": str(u.id), "full_name": u.full_name, "initials": u.initials,
                          "avatar_color": u.avatar_color, "goal": u.client_profile.get_goal_display(),
                          "trainer": u.client_profile.trainer.full_name if u.client_profile.trainer else None,
                          "current_program": current.get(u.id)} for u in rows])


class ExercisePickerView(APIView):
    """Add exercise picker in the builder: muscle chips with counts + rows."""

    permission_classes = [IsStaff]

    def get(self, request):
        qs = Exercise.objects.all()
        q = request.query_params.get("search")
        if q:
            qs = qs.filter(name__icontains=q)
        counts = dict(qs.order_by().values_list("muscle_group").annotate(n=Count("id")))
        m = request.query_params.get("muscle")
        if m:
            qs = qs.filter(muscle_group=m)
        return Response({"counts": counts, "all": sum(counts.values()),
                         "results": ExerciseMiniSerializer(qs[:300], many=True).data})


# ---------------------------------------------------------------- client plans (staff)
class ClientProgramViewSet(mixins.ListModelMixin, viewsets.GenericViewSet):
    """Client profile → Plans → Workout slot."""

    serializer_class = AssignmentSerializer
    permission_classes = [IsStaff, HasTrainerPermission]
    required_permission = None
    pagination_class = None

    def _client(self):
        try:
            return get_visible_client(self.request.user, self.kwargs["client_pk"])
        except Exception:
            from django.http import Http404

            raise Http404

    def check_permissions(self, request):
        super().check_permissions(request)
        if request.user.is_trainer and request.method not in ("GET", "HEAD", "OPTIONS"):
            if not request.user.trainer_profile.has_perm("training.programs_edit"):
                raise PermissionDenied("Your access does not include editing programs.")

    def get_queryset(self):
        return ProgramAssignment.objects.filter(client=self._client()).select_related(
            "program", "custom_program", "client", "assigned_by")

    def list(self, request, *args, **kwargs):
        qs = list(self.get_queryset())
        ser = lambda xs: AssignmentSerializer(xs, many=True).data  # noqa: E731
        return Response({
            "current": ser([a for a in qs if a.status == "active"]),
            "up_next": ser([a for a in qs if a.status == "up_next"]),
            "history": ser([a for a in qs if a.status == "ended"]),
        })

    @extend_schema(request=AssignSerializer)
    def create(self, request, client_pk=None):
        client = self._client()
        program = request.data.get("program")
        when = request.data.get("when", "now")
        if when not in ("now", "after_current"):
            raise serializers.ValidationError({"when": ["Pick when it starts."]})
        start = request.data.get("start_date")
        from django.utils.dateparse import parse_date

        a = services.assign_program(client, program, actor=request.user, when=when,
                                    start_date=parse_date(start) if start else None,
                                    notify_client=request.data.get("notify", True) is not False)
        return Response(AssignmentSerializer(a).data, status=status.HTTP_201_CREATED)

    def _get(self, pk):
        return get_object_or_404(self.get_queryset(), pk=pk)

    @action(detail=True, methods=["post"])
    def customise(self, request, client_pk=None, pk=None):
        """'Edit X for Riya' → returns the client's own copy to open in the builder."""
        a = self._get(pk)
        copy = services.customise_for_client(a, actor=request.user)
        copy = Program.objects.prefetch_related("program_weeks__days__exercises__exercise").get(id=copy.id)
        return Response(ProgramDetailSerializer(copy).data)

    @action(detail=True, methods=["get", "put"], url_path="custom-structure")
    def custom_structure(self, request, client_pk=None, pk=None):
        a = self._get(pk)
        if request.method == "PUT":
            copy = services.customise_for_client(a, actor=request.user)
            s = StructureSerializer(data=request.data)
            s.is_valid(raise_exception=True)
            services.sync_structure(copy, s.validated_data["weeks"])
            services.tell_plan_changed(copy, actor=request.user, assignments=[a])
        prog = a.custom_program or a.program
        prog = Program.objects.prefetch_related("program_weeks__days__exercises__exercise").get(id=prog.id)
        return Response(ProgramDetailSerializer(prog).data)

    @action(detail=True, methods=["post"], url_path="new-from")
    def new_from(self, request, client_pk=None, pk=None):
        """'New plan for Riya: copy of X' + optional 'Also save to the library as a new master plan'."""
        a = self._get(pk)
        name = (request.data.get("name") or f"{a.effective_program.name} (copy)").strip()[:120]
        also_master = bool(request.data.get("save_to_library"))
        # "Starts": after the current plan ends (Up next) or now (replaces it).
        when = request.data.get("when", "now")
        if when not in ("now", "after_current"):
            raise serializers.ValidationError({"when": ["Pick when it starts."]})
        with transaction.atomic():
            if also_master:
                if request.user.is_trainer and not request.user.trainer_profile.has_perm("training.use_templates"):
                    raise PermissionDenied("Ask Vimal to save new master plans.")
                master = services.duplicate_program(a.effective_program, actor=request.user, name=name)
                new_a = services.assign_program(a.client, master, actor=request.user, when=when)
            else:
                master = a.program
                copy = services.duplicate_program(a.effective_program, actor=request.user, name=name,
                                                  as_master=False, master=a.program)
                new_a = services.assign_program(a.client, master, actor=request.user, when=when)
                new_a.custom_program = copy
                new_a.save(update_fields=["custom_program"])
        return Response(AssignmentSerializer(new_a).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=["post"], url_path="reset-to-master")
    def reset_to_master(self, request, client_pk=None, pk=None):
        a = services.reset_to_master(self._get(pk), actor=request.user)
        return Response(AssignmentSerializer(a).data)

    @action(detail=True, methods=["post"])
    def replace(self, request, client_pk=None, pk=None):
        a = self._get(pk)
        new = services.assign_program(a.client, request.data.get("program"), actor=request.user)
        return Response(AssignmentSerializer(new).data)

    @action(detail=True, methods=["post"])
    def end(self, request, client_pk=None, pk=None):
        a = self._get(pk)
        if a.status == "up_next":  # Up next taken off before it starts: nothing to keep in history
            if a.custom_program_id:
                a.custom_program.soft_delete()
            a.delete()
            return Response(status=status.HTTP_204_NO_CONTENT)
        services.end_assignment(a, actor=request.user)
        return Response(AssignmentSerializer(a).data)

    @action(detail=False)
    def compare(self, request, client_pk=None):
        """A/B view: two programs side by side (ids in ?a=&b=)."""
        visible_ids = set(Program.objects.filter(
            Q(is_master=True) | Q(assignments__client=self._client()) |
            Q(id__in=ProgramAssignment.objects.filter(client=self._client()).values("custom_program"))
        ).values_list("id", flat=True))
        out = []
        for key in ("a", "b"):
            pid = request.query_params.get(key)
            p = Program.objects.filter(id=pid, id__in=visible_ids).prefetch_related(
                "program_weeks__days__exercises__exercise").first() if pid else None
            if p is None:
                raise serializers.ValidationError({key: ["Pick a plan."]})
            out.append(ProgramDetailSerializer(p, context=self.get_serializer_context()).data)
        return Response({"a": out[0], "b": out[1]})


class ClientWorkoutLogViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """Client profile → Logs → Workouts (staff, read only)."""

    permission_classes = [IsStaff]

    def get_queryset(self):
        try:
            client = get_visible_client(self.request.user, self.kwargs["client_pk"])
        except Exception:
            from django.http import Http404

            raise Http404
        return (WorkoutLog.objects.filter(client=client).exclude(status="discarded").prefetch_related("sets__exercise")
                .annotate(edit_count=Count("edits", distinct=True)).order_by("-date", "-started_at"))

    def get_serializer_class(self):
        return WorkoutLogSerializer if self.action == "retrieve" else WorkoutRowSerializer

    def _client(self):
        from django.http import Http404

        try:
            return get_visible_client(self.request.user, self.kwargs["client_pk"])
        except Exception:
            raise Http404

    @action(detail=False, url_path="exercise-details")
    def exercise_details(self, request, client_pk=None):
        """Client profile → an exercise: the same Overview / Records the client sees (tracker I59)."""
        client = self._client()
        ex = get_object_or_404(Exercise, id=request.query_params.get("exercise"))
        return Response({"exercise": ExerciseSerializer(ex, context={"request": request}).data,
                         **services.exercise_details(client, ex)})

    @action(detail=False, url_path="exercise-history")
    def exercise_history(self, request, client_pk=None):
        """Client profile → an exercise → History: every session of it, newest first, with sets and volume."""
        client = self._client()
        ex = get_object_or_404(Exercise, id=request.query_params.get("exercise"))
        page = self.paginate_queryset(services.exercise_sessions(client, ex))
        return self.get_paginated_response(services.exercise_session_rows(client, ex, page))

    def list(self, request, *args, **kwargs):
        """Workout log table: `?range=` (7d / 30d / 90d / 6m / start / plan:<id> / custom), `?page=`. Done and
        partly-done workouts, plus planned days that passed with nothing logged (status missed, no id)."""
        from apps.clients.logs import page_of
        from apps.clients.metrics import planned_workout_days, program_day_for, resolve_range

        from apps.common.calc import set_volume

        from .services import body_weights

        qs = self.get_queryset()  # 404 for a client this person may not see
        client = get_visible_client(request.user, self.kwargs["client_pk"])
        start, end = resolve_range(request.query_params, client)
        today = timezone.localdate()
        rows = []
        logs = list(qs.filter(date__range=(start, end)))
        body = body_weights(client.id)
        for w in logs:
            sets = [x for x in w.sets.all() if not x.is_warmup]
            done = w.status == "completed"
            rows.append({
                "id": str(w.id), "date": w.date, "name": w.name, "started_at": w.started_at,
                "status": ("partly" if w.sets_planned and w.sets_done < w.sets_planned else "done") if done
                else "in_progress",
                "sets_done": w.sets_done, "sets_planned": w.sets_planned,
                "volume": round(sum(set_volume(x, body(w.date)) for x in sets)), "duration_seconds": w.duration_seconds,
                "effort": w.effort, "exercises": len({x.exercise_id for x in sets if x.done}),
                "edited": w.edit_count,  # times the client changed it after finishing (M73: "Edited" badge)
                "for_date": w.for_date,  # a missed day done on this date (catch-up)
                "part_of": str(w.part_of_id) if w.part_of_id else None,  # the rest of an earlier workout, done later
            })
        logged = {w.date for w in logs if not w.for_date} | {w.for_date for w in logs if w.for_date}
        for pa in ProgramAssignment.objects.filter(client=client, start_date__lte=end).filter(
                Q(end_date__isnull=True) | Q(end_date__gte=start)).select_related("program", "custom_program"):
            last = min(end, pa.end_date or end, today - timedelta(days=1))
            for d in planned_workout_days(pa, max(start, pa.start_date), last):
                if d in logged:
                    continue
                pd = program_day_for(pa, d)
                logged.add(d)
                rows.append({
                    "id": None, "date": d, "name": pd.title if pd else "Workout", "status": "missed",
                    "sets_done": 0, "sets_planned": 0, "volume": 0, "duration_seconds": 0, "effort": None,
                    "planned": [e.exercise.name for e in pd.exercises.select_related("exercise")] if pd else [],
                })
        rows.sort(key=lambda r: (r["date"], str(r.get("started_at") or "")), reverse=True)
        for r in rows:
            r.pop("started_at", None)
        return Response(page_of(rows, request.query_params))


def _catch_up_date(user, raw, pd, today=None):
    """`for_date` of a "Start as today" workout (Vimal / Probid 9 Dec 2026): another day of THIS week (Monday to
    Sunday, earlier or later), done today. It must be that day's own planned workout, not done yet, and today must
    have no finished workout yet (one a day). None when not asked."""
    today = today or timezone.localdate()
    if not raw:
        # today's own workout after another day's was done today: it went to Remaining (one a day)
        _, own, _, _ = services.today_plan(user, today)
        if pd is not None and own is not None and pd.id == own.id and WorkoutLog.objects.filter(
                client=user, date=today, for_date__isnull=False, part_of=None, status="completed").exists():
            raise serializers.ValidationError({"for_date": ["You already did a workout today. This one is in Remaining."]})
        return None
    day = parse_date(str(raw)[:10])
    lo, hi = services.catch_up_window(today)
    if day is None or day == today or not (lo <= day <= hi):
        raise serializers.ValidationError({"for_date": ["Only a workout of this week can be done today."]})
    if services.worked_on(user, today):
        raise serializers.ValidationError({"for_date": ["You already did a workout today. Do this one another day."]})
    _, planned, _, _ = services.today_plan(user, day)
    if pd is None or planned is None or planned.id != pd.id or not pd.has_workout:
        raise serializers.ValidationError({"for_date": ["That is not the workout planned for that day."]})
    if day in services.done_days(user, day, day):
        raise serializers.ValidationError({"for_date": ["That day's workout is already done."]})
    return day


# ---------------------------------------------------------------- client app
class MyRemainingView(APIView):
    """Train → Remaining (Probid 9 Dec 2026): this week's workouts not done yet, each with Start as today.
    `today_done` = a workout was finished today, so none can start today (one a day)."""

    permission_classes = [IsClient]

    def get(self, request):
        items, busy = services.remaining_workouts(request.user, with_today=True)
        live = WorkoutLog.objects.filter(client=request.user, status="in_progress").exists()
        # days before today of this week with no workout finished on them: a remaining workout can be logged on
        # one of them afterwards (Probid 26 Dec: done that day, not logged)
        return Response({"items": items, "today_done": busy, "in_progress": live,
                         "log_days": services.free_past_days(request.user)})


class MyTrainView(APIView):
    """Train tab: week strip, today's workout with targets, last time and PRs, the running workout."""

    permission_classes = [IsClient]

    def get(self, request):
        from django.utils.dateparse import parse_date

        from apps.activity.dashboard import _day_minutes, _person, plan_starts
        from apps.checkins.models import WeightLog
        from apps.scheduling.models import Session

        u = request.user
        day = parse_date(request.query_params.get("date") or "") or timezone.localdate()
        pa, pd, strip, week = services.today_plan(u, day)
        exercises, rows = [], []
        # What this day shows (Vimal / Probid 9 Dec 2026, flexible week):
        # 1. its own workout done on it; 2. else another day's workout done on it ("Start as today"): the card shows
        # THAT workout, done, and the day's own one goes to Remaining; 3. else its own workout done on another day
        # ("Done on Wed").
        # The rest of an earlier workout done later (`part_of`, Probid 23 Dec) never stands for a day here.
        done_qs = WorkoutLog.objects.filter(client=u, status="completed", part_of=None).prefetch_related("sets")
        own_on = done_qs.filter(date=day, for_date__isnull=True).first()
        # own=1: the day's own planned workout (the Start sheet from Remaining), not another day's done on it
        other_on = None if own_on or request.query_params.get("own") == "1" else done_qs.filter(
            date=day, for_date__isnull=False).first()
        done_today = own_on or other_on or done_qs.filter(for_date=day).exclude(date=day).first()
        if other_on and other_on.program_day_id:
            pd = other_on.program_day
        in_progress = (WorkoutLog.objects.filter(client=u, status="in_progress").prefetch_related("sets").first())
        here = in_progress if in_progress and (in_progress.for_date or in_progress.date) == day else done_today
        # The logger of one workout (`workout`, a catch-up or the rest of one) or of the rest still to log (`part`,
        # a finished workout): that workout's own day plan, and for the rest only the exercises left in it.
        only = None
        wanted = request.query_params.get("workout") or request.query_params.get("part")
        if wanted:
            try:
                wl_q = WorkoutLog.objects.filter(client=u).exclude(status="discarded").prefetch_related("sets")
                wl_x = wl_q.filter(id=wanted).first()
            except (ValueError, DjangoValidationError):
                wl_x = None
            if wl_x is None:
                raise serializers.ValidationError({"workout": ["That workout was not found."]})
            if wl_x.program_day_id is None:  # a free workout: no plan of its own, the day stays as it is
                wanted = None
        if wanted:
            pd = wl_x.program_day
            if request.query_params.get("part"):
                if wl_x.part_of_id or wl_x.status != "completed":
                    raise serializers.ValidationError({"workout": ["That workout was not found."]})
                only = {e.id for e in services.left_exercises(wl_x)}
            else:
                here = wl_x
                if wl_x.part_of_id:
                    only = {s.program_exercise_id for s in wl_x.sets.all()}
        # what the day's finished workout still has left (Probid 23 Dec): ticked in a later part, or "Remaining"
        base = done_today if done_today is not None and pd is not None and done_today.program_day_id == pd.id \
            and not wanted else None
        left_ids = {e.id for e in services.left_exercises(base)} if base else set()
        parts = list(base.parts.filter(status="completed").prefetch_related("sets").order_by("date", "started_at")) \
            if base else []
        lo, hi = services.catch_up_window()
        if pd:  # a rest day can carry optional light work from the coach (Probid 1 Dec)
            rows = list(pd.exercises.select_related("exercise", "exercise__video"))
            if only is not None:
                rows = [e for e in rows if e.id in only]
            ids = [e.exercise_id for e in rows]
            # a past day shows what was done before it (yesterday's log, H51a)
            last = services.last_performance(u, ids, before=day if day < timezone.localdate() else None)
            prs = services.personal_bests(u, ids)
            prefs = {p.exercise_id: p for p in ClientExercisePref.objects.filter(client=u, exercise_id__in=ids)}
            for e in rows:
                d = ProgramExerciseSerializer(e).data
                d["exercise_full"] = ExerciseSerializer(e.exercise, context={"request": request}).data
                if e.override:
                    d["exercise_full"].update({k: v for k, v in e.override.items() if k in d["exercise_full"]})
                    if "video" in e.override:  # this program's own video / picture
                        from apps.content.library import media_of
                        from apps.content.models import ContentItem

                        own = ContentItem.objects.filter(id=e.override["video"]).first() if e.override["video"] else None
                        d["exercise_full"]["media"] = media_of(own, request)
                        d["exercise_full"]["video_title"] = own.title if own else None
                if e.alternatives:  # coach's alternatives (Q5): the full JSON, so one tap logs it like a picked one
                    alts = {str(x.id): x for x in Exercise.objects.filter(id__in=e.alternatives).select_related("video")}
                    d["alternatives_full"] = [ExerciseSerializer(alts[str(i)], context={"request": request}).data
                                              for i in e.alternatives if str(i) in alts]
                d["last_time"] = last.get(e.exercise_id)
                pref = prefs.get(e.exercise_id)
                d["focus_metric"] = pref.focus_metric if pref else "volume"
                # the client's own rest timers (null = the plan's); ignored while the coach has locked rest
                d["rest_pref"] = ({"work": pref.rest_work, "warmup": pref.rest_warmup, "drop": pref.rest_drop}
                                  if pref and not e.rest_locked else None)
                d["pr"] = prs.get(e.exercise_id)
                mine = [s for w in ([here] if here else []) + ([] if wanted else parts) for s in w.sets.all()
                        if s.exercise_id == e.exercise_id]
                d["sets_done"] = sum(1 for s in mine if s.done and not s.is_warmup)
                d["left"] = e.id in left_ids  # planned, not done yet: under "Remaining" on the card
                # done later in its own part: "Done Wed"
                d["done_on"] = next((w.date for w in parts if any(s.done and s.exercise_id == e.exercise_id
                                                                   for s in w.sets.all())), None)
                exercises.append(d)
        start = timezone.make_aware(timezone.datetime.combine(day, timezone.datetime.min.time()))
        session = (Session.objects.filter(client=u, start__gte=start, start__lt=start + timedelta(days=1),
                                          status="booked").select_related("trainer").order_by("start").first())
        trainer = u.client_profile.trainer
        weigh = WeightLog.objects.filter(client=u).order_by("-date").first()
        live = None
        if in_progress:
            sets = [s for s in in_progress.sets.all() if not s.is_warmup]
            live = {"id": str(in_progress.id), "name": in_progress.name, "date": in_progress.date,
                    "for_date": in_progress.for_date, "part_of": str(in_progress.part_of_id or "") or None,
                    "started_at": in_progress.started_at, "paused_at": in_progress.paused_at,
                    "sets_done": sum(1 for s in sets if s.done), "sets_total": len(sets)}
        return Response({
            "date": day,
            "week": week,
            "weeks": pa.effective_program.weeks if pa else None,
            "program": pa.effective_program.name if pa else None,
            # no plan yet but one is assigned for later: "Your plan starts Mon 21 Dec" (AK 7)
            "plan_starts": None if pa else plan_starts(u, timezone.localdate(), "workout"),
            "strip": strip,
            "day": {"id": pd.id, "name": pd.title if rows or not pd.is_rest else "", "is_rest": pd.is_rest,
                    "note": pd.rest_note,
                    "minutes": _day_minutes(rows)} if pd else None,
            "exercises": exercises,
            "completed_today": WorkoutRowSerializer(done_today).data if done_today else None,
            # Probid 23 Dec: the rest of the day's finished workout, logged later on its own day ("Log now")
            "left": {"workout": str(base.id), "count": len(left_ids), "can_log": services.can_log_left(base)}
            if base and left_ids else None,
            "parts": [{"id": str(w.id), "date": w.date, "sets_done": w.sets_done,
                       "exercises": len({s.exercise_id for s in w.sets.all() if s.done})} for w in parts],
            # another day's workout done on this day, shown on this card: "Tuesday's workout, done today"
            "done_for": other_on.for_date if other_on else None,
            # a workout was finished today (one a day): no Start as today anywhere
            "today_done": services.worked_on(u, timezone.localdate()),
            # the week as a list (phone Train page, design B): each date's row + done / planned counts
            "this_week": {k: v for k, v in services.week_status(u).items()
                          if k in ("planned", "done", "days", "remaining")},
            # a missed day of this week whose workout can be done today (Start today)
            "can_catch_up": bool(pd and rows and pd.has_workout and not done_today and lo <= day <= hi
                                 and day != timezone.localdate() and not in_progress
                                 and not services.worked_on(u, timezone.localdate())),
            # a free past day of this week (rest / missed): other workouts of the week that can be logged on it,
            # each counting for its own day (Probid 1 Jan 2027: rest Thursday, did Friday's on it)
            "log_here": services.log_here(u, day),
            # Start sheet: "Last performed: 3 September" (this day of the plan, else a workout of the same name)
            "last_performed": _last_performed(u, pd, day) if pd and rows else None,
            "in_progress": live,
            "trainer": _person(trainer) if trainer else None,
            "session": {"id": str(session.id), "start": session.start, "end": session.end,
                        "trainer": _person(session.trainer), "place": session.place, "is_call": session.is_call}
            if session else None,
            "bodyweight_kg": float(weigh.weight_kg) if weigh else None,
        })


def _last_performed(user, pd, day):
    qs = WorkoutLog.objects.filter(client=user, status="completed", date__lt=day)
    return (qs.filter(program_day=pd).order_by("-date").values_list("date", flat=True).first()
            or (qs.filter(name=pd.name).order_by("-date").values_list("date", flat=True).first() if pd.name else None))


class MyExercisePrefView(APIView):
    """Logger → Focus metric and Rest timers of one exercise (`PUT me/exercise-prefs/<exercise id>/`).

    Send only what changes: `focus_metric`, and / or `rest_work`, `rest_warmup`, `rest_drop` in seconds (null = back to
    the plan's). Rest cannot be changed while the coach has locked it in the client's plan (G47). Safe to send again.
    """

    permission_classes = [IsClient]
    REST = ("rest_work", "rest_warmup", "rest_drop")

    def put(self, request, exercise_id):
        ex = get_object_or_404(Exercise, id=exercise_id)
        data, changes = request.data, {}
        if "focus_metric" in data:
            if data["focus_metric"] not in FocusMetric.values:
                raise serializers.ValidationError({"focus_metric": ["Pick one of the focus metrics."]})
            changes["focus_metric"] = data["focus_metric"]
        rest = {k: data[k] for k in self.REST if k in data}
        for k, v in rest.items():
            if v is not None and (not isinstance(v, int) or isinstance(v, bool) or not 0 <= v <= 900):
                raise serializers.ValidationError({k: ["Rest is 0:00 to 15:00."]})
        if rest:
            pa, _, _, _ = services.today_plan(request.user, timezone.localdate())
            if pa and ProgramExercise.objects.filter(day__week__program=pa.effective_program, exercise=ex,
                                                     rest_locked=True).exists():
                raise Conflict("Your coach has set the rest for this exercise.", code="rest_locked")
            changes.update(rest)
        if not changes:
            raise serializers.ValidationError({"focus_metric": ["Nothing to change."]})
        pref, _ = ClientExercisePref.objects.update_or_create(client=request.user, exercise=ex, defaults=changes)
        return Response({"exercise": str(ex.id), "focus_metric": pref.focus_metric,
                         **{k: getattr(pref, k) for k in self.REST}})


class MyWorkoutViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """The logger. Start → tick sets → finish (or discard / restart / clear)."""

    permission_classes = [IsClient]

    def get_queryset(self):
        qs = WorkoutLog.objects.filter(client=self.request.user)
        if self.action == "list":
            qs = (qs.filter(status="completed").prefetch_related("sets__exercise")
                  .annotate(edit_count=Count("edits", distinct=True)).order_by("-date", "-started_at"))
            if self.request.query_params.get("whole") == "1":
                qs = qs.filter(part_of=None)  # whole workouts only: the finish page's "your 13th workout" (Probid 25 Dec)
            name = (self.request.query_params.get("name") or "").strip()
            return qs.filter(name=name) if name else qs
        return qs.prefetch_related("sets__exercise")

    def list(self, request, *args, **kwargs):
        """Past workouts, newest first. `name` keeps one workout ("this workout only")."""
        res = super().list(request, *args, **kwargs)
        first = self.get_queryset().order_by("date").values_list("date", flat=True).first()
        if isinstance(res.data, dict):
            res.data["since"] = first
        return res

    def get_serializer_class(self):
        return WorkoutRowSerializer if self.action == "list" else WorkoutLogSerializer

    @action(detail=True, methods=["post"], url_path="form-video")
    def form_video(self, request, pk=None):
        """A form check: a short clip of one set (MP4 / MOV, up to 100 MB). The coach gets a notice and sees it in
        the workout log with Watch."""
        from apps.training.frames import ffmpeg_exe, probe_source

        from .models import FormVideo
        from .serializers import form_video_json

        w = self.get_object()
        f = request.FILES.get("file")
        ext = f.name.rsplit(".", 1)[-1].lower() if f and "." in f.name else ""
        if not f or ext not in ("mp4", "mov", "m4v", "webm"):
            raise serializers.ValidationError({"file": ["Send an MP4 or MOV video."]})
        if f.size > 100 * 1024 * 1024:
            raise serializers.ValidationError({"file": ["Up to 100 MB. Film just one set."]})
        ex = request.data.get("exercise")
        if not ex or not Exercise.objects.filter(id=ex).exists():  # the sets may still be in the outbox
            raise serializers.ValidationError({"exercise": ["Pick an exercise from this workout."]})
        try:
            n = int(request.data.get("set_number") or 0) or None
        except ValueError:
            n = None
        v = FormVideo.objects.create(workout=w, exercise_id=ex, set_number=n, file=f, file_size=f.size,
                                     note=(request.data.get("note") or "")[:300])
        exe = ffmpeg_exe()
        if exe:
            try:
                src = v.file.path
            except NotImplementedError:
                src = v.file.url
            secs = probe_source(exe, src)[0]
            if secs is not None:
                FormVideo.objects.filter(id=v.id).update(duration_seconds=secs)
                v.duration_seconds = secs
        u = request.user
        what = f"{v.exercise.name}" + (f", set {n}" if n else "")
        activity_log("sent a form video", "workout", actor=u, target=u, target_label=what, client=u)
        trainer = getattr(u.client_profile, "trainer", None)
        if trainer:
            notify([trainer], "form_video", f"{u.full_name.split(' ')[0]} sent a form video", what, actor=u,
                   data={"route": f"/clients/{u.id}?tab=logs&workout={w.id}"})
        return Response(form_video_json(v, request), status=201)

    def create(self, request):
        """Start workout (returns the open one if a workout is already running)."""
        pd = None
        if request.data.get("program_day"):
            pa, today_pd, _, _ = services.today_plan(request.user)
            pd = get_object_or_404(ProgramDay, id=request.data["program_day"],
                                   week__program__in=[pa.effective_program] if pa else [])
        if request.data.get("part_of"):
            # the rest of a finished workout, logged now on its own (Probid 23 Dec)
            open_one = WorkoutLog.objects.filter(client=request.user, status="in_progress").first()
            if open_one:
                wl = self.get_queryset().get(id=open_one.id)
                return Response(WorkoutLogSerializer(wl).data, status=200)
            try:
                parent = WorkoutLog.objects.filter(client=request.user, status="completed", part_of=None,
                                                   id=request.data["part_of"]).first()
            except (ValueError, DjangoValidationError):
                parent = None
            if parent is None:
                raise serializers.ValidationError({"part_of": ["That workout was not found."]})
            if not services.left_exercises(parent):
                raise serializers.ValidationError({"part_of": ["Every exercise of this workout is logged."]})
            if not services.can_log_left(parent):
                raise serializers.ValidationError({"part_of": ["Only a workout of this week can be finished now."]})
            wl = services.start_part(request.user, parent)
            return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data, status=201)
        for_date = _catch_up_date(request.user, request.data.get("for_date"), pd)
        wl, created = services.start_workout(request.user, program_day=pd, name=request.data.get("name", ""),
                                             for_date=for_date)
        wl = self.get_queryset().get(id=wl.id)
        return Response(WorkoutLogSerializer(wl).data, status=201 if created else 200)

    def _open(self, pk):
        return get_object_or_404(WorkoutLog, id=pk, client=self.request.user, status="in_progress")

    @extend_schema(request=StateSerializer)
    @action(detail=True, methods=["put"], url_path="state")
    def state(self, request, pk=None):
        """Save the running workout as it is now (timer and every set). Safe to send again."""
        wl = self._open(pk)
        s = StateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        new_best = services.save_state(wl, s.validated_data)
        data = WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data
        return Response({**data, "new_best": new_best})

    @action(detail=True, methods=["post"])
    def pause(self, request, pk=None):
        """The client left Train: the timer stops. Safe to send again."""
        wl = self._open(pk)
        if not wl.paused_at:
            # `at` = when the phone left Train (the request may arrive later from the outbox)
            at = parse_datetime(str(request.data.get("at") or ""))
            now = timezone.now()
            wl.paused_at = min(max(at, wl.started_at), now) if at and timezone.is_aware(at) else now
            wl.save(update_fields=["paused_at", "updated_at"])
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data)

    @action(detail=True, methods=["post"])
    def resume(self, request, pk=None):
        """Continue workout: the timer goes on from where it stopped."""
        wl = self._open(pk)
        if wl.paused_at:
            wl.started_at += timezone.now() - wl.paused_at
            wl.paused_at = None
            wl.save(update_fields=["started_at", "paused_at", "updated_at"])
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data)

    @action(detail=False, url_path="exercise-history")
    def exercise_history(self, request):
        """Logger → Past workouts: only this exercise, newest first, its sets in each workout."""
        ex = get_object_or_404(Exercise, id=request.query_params.get("exercise"))
        page = self.paginate_queryset(services.exercise_sessions(request.user, ex))
        return self.get_paginated_response(services.exercise_session_rows(request.user, ex, page))

    @action(detail=False, url_path="exercises")
    def exercises(self, request):
        """Logger → Add exercise (Probid 30 Nov): the exercise library to pick from. ?search= ?muscle_group=."""
        qs = Exercise.objects.select_related("video").order_by("name")
        q = (request.query_params.get("search") or "").strip()
        if q:
            qs = qs.filter(Q(name__icontains=q) | Q(primary_muscle__icontains=q))
        if request.query_params.get("muscle_group"):
            qs = qs.filter(muscle_group=request.query_params["muscle_group"])
        page = self.paginate_queryset(qs)
        return self.get_paginated_response(ExerciseSerializer(page, many=True, context={"request": request}).data)

    @action(detail=False, url_path="exercise-details")
    def exercise_details(self, request):
        """Exercise details (tracker I59): the exercise (Overview) and its records, for the client."""
        ex = get_object_or_404(Exercise, id=request.query_params.get("exercise"))
        return Response({"exercise": ExerciseSerializer(ex, context={"request": request}).data,
                         **services.exercise_details(request.user, ex)})

    @extend_schema(request=EditWorkoutSerializer)
    @action(detail=True, methods=["get", "put"])
    def edit(self, request, pk=None):
        """Edit a finished workout of this week (Train → Edit workout, tracker H51-H53): start, end and every
        set. Saves a new version; time, sets and bests are worked out again; the coach sees the change.
        GET: the workout and, per exercise, the sets of the workout before it (the PREVIOUS column, Probid 19 Nov)."""
        wl = get_object_or_404(WorkoutLog, id=pk, client=request.user, status="completed")
        if request.method == "GET":
            ids = list({s.exercise_id for s in wl.sets.all()})
            prev = services.last_performance(request.user, ids, before=wl.date + timedelta(days=1), exclude=wl.id)
            return Response({
                "workout": WorkoutLogSerializer(self.get_queryset().get(id=wl.id), context={"request": request}).data,
                "previous": {str(k): v for k, v in prev.items()},
            })
        s = EditWorkoutSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        # any day of this week can be edited, on a Monday last Sunday too (Probid 5 Dec); older ones are history
        first = services.edit_window_start()
        if wl.date < first or timezone.localdate(s.validated_data["started_at"]) < first:
            raise serializers.ValidationError({"started_at": ["Only this week's workouts can be edited."]})
        services.edit_workout(wl, actor=request.user, **s.validated_data)
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id), context={"request": request}).data)

    @action(detail=True, methods=["post"])
    def remove(self, request, pk=None):
        """Edit page ⋯ → Delete this workout: a finished workout of today / yesterday logged by mistake."""
        wl = get_object_or_404(WorkoutLog, id=pk, client=request.user, status="completed")
        services.remove_workout(wl, actor=request.user)
        return Response(status=status.HTTP_204_NO_CONTENT)

    @extend_schema(request=PastWorkoutSerializer)
    @action(detail=False, methods=["post"])
    def past(self, request):
        """Log a missed workout of this week afterwards (H51a, Probid 5 Dec). Older days can only be looked at."""
        s = PastWorkoutSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = dict(s.validated_data)
        day = d.pop("date")
        for_date = d.pop("for_date", None)
        if for_date == day:
            for_date = None
        today = timezone.localdate()
        # a missed day of this week (on a Monday last Sunday too), Probid 5 Dec; today goes through the logger
        if not services.edit_window_start() <= day < today:
            raise serializers.ValidationError({"date": ["Only a missed day of this week can be logged afterwards."]})
        if for_date is not None:
            # another day's workout logged on this day (Probid 26 Dec: "Wednesday's workout, done on Thursday"):
            # both days in THIS week (Monday to Sunday), like Remaining; nothing from or to last week
            lo, hi = services.catch_up_window(today)
            if not lo <= day:
                raise serializers.ValidationError({"date": ["Pick a day of this week."]})
            if not lo <= for_date <= hi:
                raise serializers.ValidationError({"for_date": ["Only a workout of this week can be logged."]})
        plan_day = for_date or day
        pa, _, _, _ = services.today_plan(request.user, plan_day)
        pd = None
        if d.get("program_day"):
            pd = get_object_or_404(ProgramDay, id=d["program_day"],
                                   week__program__in=[pa.effective_program] if pa else [])
        d.pop("program_day", None)
        if for_date is not None:
            from apps.clients.metrics import active_program, program_day_for

            own = program_day_for(active_program(request.user, for_date), for_date)
            if pd is None or own is None or own.id != pd.id:
                raise serializers.ValidationError({"program_day": ["That is not the workout of that day."]})
        if pd is not None and plan_day in services.done_days(request.user, plan_day, plan_day):
            raise serializers.ValidationError({"date": ["This workout is already done. Edit it instead."]})
        # one workout a day (Probid 9 Dec), for a day logged afterwards too
        if services.worked_on(request.user, day):
            raise serializers.ValidationError({"date": ["A workout is already logged on that day. One workout a day."]})
        wl = services.log_past_workout(request.user, day=day, program_day=pd, name=d.pop("name", ""),
                                       for_date=for_date, **d)
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id), context={"request": request}).data,
                        status=201)

    @action(detail=True, methods=["post"])
    def reopen(self, request, pk=None):
        """'Log more sets' after finishing: the same workout runs again. The added part is timed from 0:00 and is
        added to the first total at the next finish (`WorkoutLog.segments`)."""
        wl = get_object_or_404(WorkoutLog, id=pk, client=request.user, status="completed")
        if WorkoutLog.objects.filter(client=request.user, status="in_progress").exclude(id=wl.id).exists():
            raise serializers.ValidationError({"workout": ["Finish the workout you are doing first."]})
        wl.status = WorkoutLog.Status.IN_PROGRESS
        wl.started_at = timezone.now()
        wl.finished_at = None
        wl.paused_at = None
        wl.reopened_at = wl.started_at
        wl.save(update_fields=["status", "started_at", "finished_at", "paused_at", "reopened_at", "updated_at"])
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data)

    @extend_schema(request=FeedbackSerializer)
    @action(detail=True, methods=["post"])
    def feedback(self, request, pk=None):
        """'Save and send to Aman': effort and the note, after the workout is saved."""
        wl = get_object_or_404(WorkoutLog, id=pk, client=request.user, status="completed")
        s = FeedbackSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        wl.effort = s.validated_data["effort"]
        wl.note = s.validated_data.get("note", "")
        wl.save(update_fields=["effort", "note", "updated_at"])
        trainer = request.user.client_profile.trainer
        if trainer:
            from apps.notifications.realtime import send_to_user

            transaction.on_commit(lambda: send_to_user(trainer.id, "client_activity", {
                "client": str(request.user.id), "kind": "workout_feedback", "workout": str(wl.id)}))
        return Response(WorkoutRowSerializer(wl).data)

    @action(detail=True, methods=["post"], url_path="sets")
    def add_set(self, request, pk=None):
        wl = self._open(pk)
        ex = get_object_or_404(Exercise, id=request.data.get("exercise"))
        n = (wl.sets.filter(exercise=ex).order_by("-set_number").values_list("set_number", flat=True).first() or 0)
        pe = wl.sets.filter(exercise=ex).values_list("program_exercise", flat=True).first()
        s = SetLog.objects.create(workout=wl, exercise=ex, set_number=n + 1, program_exercise_id=pe,
                                  is_bodyweight=bool(request.data.get("is_bodyweight")),
                                  is_warmup=bool(request.data.get("is_warmup")))
        return Response(SetLogSerializer(s).data, status=201)

    @action(detail=True, methods=["patch", "delete"], url_path=r"sets/(?P<set_id>\d+)")
    def set_detail(self, request, pk=None, set_id=None):
        wl = self._open(pk)
        s = get_object_or_404(SetLog, id=set_id, workout=wl)
        if request.method == "DELETE":
            data = SetLogSerializer(s).data  # returned so the app can Undo by re-adding
            s.delete()
            return Response(data)
        ser = SetLogSerializer(s, data=request.data, partial=True)
        ser.is_valid(raise_exception=True)
        done = ser.validated_data.pop("done", None)
        for f in ("program_exercise", "exercise", "set_number"):
            ser.validated_data.pop(f, None)
        ser.save()
        is_pr = False
        if done is not None:
            is_pr = services.mark_set(s, done=done)
        return Response({**SetLogSerializer(s).data, "new_best": is_pr})

    @action(detail=True, methods=["post"], url_path="restore-set")
    def restore_set(self, request, pk=None):
        """Undo of 'Delete set'."""
        wl = self._open(pk)
        ser = SetLogSerializer(data=request.data)
        ser.is_valid(raise_exception=True)
        s = ser.save(workout=wl)
        return Response(SetLogSerializer(s).data, status=201)

    @extend_schema(request=FinishSerializer)
    @action(detail=True, methods=["post"])
    def finish(self, request, pk=None):
        wl = self._open(pk)
        s = FinishSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        # no empty workout: at least one set ticked (Probid 27 Dec); after "Log more sets" the earlier sets count
        if not wl.reopened_at and not wl.sets.filter(done=True).exists():
            raise serializers.ValidationError({"sets": ["Tick a set to finish this workout, or cancel it."]})
        services.finish_workout(wl, **s.validated_data)
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data)

    @action(detail=True, methods=["post"])
    def discard(self, request, pk=None):
        """Nothing is saved. After "Log more sets" only the sets ticked since then go: the finished
        workout is kept as it was (same time, effort and note)."""
        wl = self._open(pk)
        if wl.reopened_at and not request.data.get("all"):  # "all": the whole workout goes (today only, Probid 17 Nov)
            at = wl.reopened_at
            wl.sets.exclude(done=True, done_at__lt=at).delete()
            wl.status = WorkoutLog.Status.COMPLETED
            wl.finished_at = at
            wl.started_at = at - timedelta(seconds=wl.duration_seconds)
            wl.paused_at = None
            wl.reopened_at = None
            wl.sets_done = wl.sets.filter(done=True, is_warmup=False).count()
            wl.save()
            return Response(status=204)
        wl.status = WorkoutLog.Status.DISCARDED
        wl.save(update_fields=["status"])
        wl.sets.all().delete()
        return Response(status=204)

    @action(detail=True, methods=["post"])
    def restart(self, request, pk=None):
        """Timer from 0:00. Returns the previous start so Undo can put it back."""
        wl = self._open(pk)
        prev = wl.started_at
        wl.started_at = timezone.now() if not request.data.get("started_at") else request.data["started_at"]
        fields = ["started_at"]
        if request.data.get("fresh") and wl.reopened_at:
            # Restart after "Log more sets": the whole workout starts again, the earlier finished part is gone too
            wl.reopened_at = None
            wl.segments = []
            wl.duration_seconds = 0
            fields += ["reopened_at", "segments", "duration_seconds"]
        wl.save(update_fields=[*fields, "updated_at"])
        return Response({"started_at": wl.started_at, "previous_started_at": prev})

    @action(detail=True, methods=["post"], url_path="clear-sets")
    def clear_sets(self, request, pk=None):
        """'Remove logged work': un-tick every set (Undo re-ticks the returned ids)."""
        wl = self._open(pk)
        ids = list(wl.sets.filter(done=True).values_list("id", flat=True))
        wl.sets.filter(id__in=ids).update(done=False, done_at=None, is_pr=False)
        return Response({"cleared": ids})

    @action(detail=False, methods=["post"])
    def sync(self, request):
        """A whole workout logged offline, sent when the network is back (send an Idempotency-Key)."""
        from apps.common.utils import sync_day, sync_time

        d = request.data
        sets = d.get("sets") or []
        if not isinstance(sets, list) or len(sets) > 200:
            raise serializers.ValidationError({"sets": ["Send up to 200 sets."]})
        day = sync_day(d.get("date"))
        pa, _, _, _ = services.today_plan(request.user, day)
        pd = None
        if d.get("program_day"):
            pd = ProgramDay.objects.filter(id=d["program_day"],
                                           week__program=pa.effective_program if pa else None).first()
        for_date = _catch_up_date(request.user, d.get("for_date"), pd, today=day)
        fin = FinishSerializer(data={k: d[k] for k in ("effort", "note", "duration_seconds", "time_breakdown")
                                     if k in d})
        fin.is_valid(raise_exception=True)
        with transaction.atomic():
            wl = WorkoutLog.objects.create(client=request.user, assignment=pa, program_day=pd,
                                           name=(d.get("name") or (pd.name if pd else "Workout"))[:80], date=day,
                                           for_date=for_date,
                                           started_at=sync_time(d.get("started_at")),
                                           sets_planned=sum(e.sets for e in pd.exercises.all()) if pd else 0)
            for row in sets:
                ser = SetLogSerializer(data=row)
                ser.is_valid(raise_exception=True)
                sl = ser.save(workout=wl)
                if row.get("done"):
                    sl.done_at = sync_time(row.get("done_at"))
                    sl.save(update_fields=["done_at"])
                    services.mark_set(sl, done=True)
            skips = SkipSerializer(data=d.get("skipped") or [], many=True)
            skips.is_valid(raise_exception=True)
            if skips.validated_data:
                services.set_skipped(wl, skips.validated_data[:30])
            services.finish_workout(wl, **fin.validated_data)
            if d.get("finished_at"):
                wl.finished_at = sync_time(d["finished_at"])
                wl.save(update_fields=["finished_at"])
        return Response(WorkoutLogSerializer(self.get_queryset().get(id=wl.id)).data, status=201)

    @action(detail=True, methods=["post"], url_path="retick-sets")
    def retick_sets(self, request, pk=None):
        wl = self._open(pk)
        ids = [int(i) for i in request.data.get("ids", []) if str(i).isdigit()]
        wl.sets.filter(id__in=ids).update(done=True, done_at=timezone.now())
        return Response({"reticked": len(ids)})


def _is_uuid(v):
    import uuid

    try:
        uuid.UUID(str(v))
    except ValueError:
        return False
    return True


# ---------------------------------------------------------------- day swaps (tracker Q3)
class _SwapBody(serializers.Serializer):
    date = serializers.DateField()
    to = serializers.DateField()


def _swap_page(client, day=None):
    """The swap picker's week: its 7 days, the Monday it starts on and how many weeks ahead staff may go."""
    from . import swaps

    days = swaps.week_days(client, day)
    return {"days": days, "week": days[0]["date"], "weeks_ahead": swaps.WEEKS_AHEAD}


class MySwapsView(APIView):
    """Train → ⋯ → Swap day: this week's days, swap today with a later day, undo."""

    permission_classes = [IsClient]

    def get(self, request):
        return Response(_swap_page(request.user))

    def post(self, request):
        from . import swaps

        s = _SwapBody(data=request.data)
        s.is_valid(raise_exception=True)
        swaps.swap(request.user, s.validated_data["date"], s.validated_data["to"], actor=request.user)
        return Response(_swap_page(request.user), status=status.HTTP_201_CREATED)


class MySwapView(APIView):
    permission_classes = [IsClient]

    def delete(self, request, pk):
        from . import swaps
        from .models import DaySwap

        s = get_object_or_404(DaySwap, pk=pk, client=request.user)
        if s.by_id != request.user.id:  # the coach's swap stays until the coach undoes it
            raise PermissionDenied("Your coach made this swap. Ask them to undo it.")
        swaps.undo(s, actor=request.user)
        return Response(_swap_page(request.user))


class ClientWeekView(APIView):
    """Client profile → Plans → Workout → This week (Probid 9 Dec): done / remaining workouts and the ones done on
    another day. Vimal and the client's coach only."""

    permission_classes = [IsStaff]

    def get(self, request, client_pk):
        try:
            c = get_visible_client(request.user, client_pk)
        except Exception:
            from django.http import Http404

            raise Http404
        from django.utils.dateparse import parse_date

        # ?week=yyyy-mm-dd: an earlier week (what was left undone, Probid 9 Dec)
        return Response(services.week_status(c, week_of=parse_date(request.query_params.get("week") or "")))


class ClientSwapsView(APIView):
    """Client profile → Plans → Workout → Swap days (Vimal and the coach): any two days of one week, from today on,
    this week or a later one (`?week=`)."""

    permission_classes = [IsStaff]

    def _client(self, client_pk):
        try:
            return get_visible_client(self.request.user, client_pk)
        except Exception:
            from django.http import Http404

            raise Http404

    def get(self, request, client_pk):
        from django.utils.dateparse import parse_date

        # ?week=yyyy-mm-dd: a later week (any day of it), up to swaps.WEEKS_AHEAD weeks from now
        try:
            day = parse_date(request.query_params.get("week") or "")
        except ValueError:
            day = None
        return Response(_swap_page(self._client(client_pk), day))

    def post(self, request, client_pk):
        from . import swaps

        c = self._client(client_pk)
        s = _SwapBody(data=request.data)
        s.is_valid(raise_exception=True)
        swaps.swap(c, s.validated_data["date"], s.validated_data["to"], actor=request.user)
        return Response(_swap_page(c, s.validated_data["date"]), status=status.HTTP_201_CREATED)


class ClientSwapView(ClientSwapsView):
    def delete(self, request, client_pk, pk):
        from . import swaps
        from .models import DaySwap

        c = self._client(client_pk)
        sw = get_object_or_404(DaySwap, pk=pk, client=c)
        day = sw.first
        swaps.undo(sw, actor=request.user)
        return Response(_swap_page(c, day))
