import json
from datetime import timedelta

from django.db import transaction
from django.db.models import Count, Prefetch, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import mixins, serializers, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.activity.services import log as activity_log
from apps.clients.services import get_visible_client, visible_clients
from apps.common.mixins import SoftDeleteViewMixin
from apps.common.pagination import TimelineCursorPagination
from apps.common.permissions import IsClient, IsStaff

from . import library, services
from .defaults import TEMPLATES
from .queue import REVIEW_TYPES, review_queue, staff_submissions
from .models import Form, FormRequest, Measurement, PhotoSet, ProgressPhoto, Question, Submission, WeightLog
from .serializers import (
    FormCreateSerializer,
    FormDetailSerializer,
    FormRequestSerializer,
    FormRowSerializer,
    MeasurementSerializer,
    PhotoSetSerializer,
    ProgressPhotoSerializer,
    QuestionsSerializer,
    ReviewSerializer,
    SubmissionDetailSerializer,
    SubmissionRowSerializer,
    WeightLogSerializer,
)


def _client_or_404(user, pk):
    try:
        return get_visible_client(user, pk)
    except Exception:
        from django.http import Http404

        raise Http404


def _senders():
    """Form id → names of automations that send it ('Client onboarding · on approval')."""
    from apps.automations.models import Automation, Step

    out = {}
    for s in Step.objects.filter(kind="form", automation__deleted_at__isnull=True).select_related("automation"):
        fid = s.config.get("form")
        if fid:
            a = s.automation
            out.setdefault(fid, []).append(f"{a.name} · {a.get_trigger_display().lower()}" if a.trigger else a.name)
    return {k: v for k, v in out.items()}


# ---------------------------------------------------------------- forms (staff)
class FormViewSet(SoftDeleteViewMixin, viewsets.ModelViewSet):
    permission_classes = [IsStaff]
    search_fields = ["name"]
    ordering = ["-updated_at"]
    http_method_names = ["get", "post", "patch", "put", "delete"]

    def check_permissions(self, request):
        super().check_permissions(request)
        u = request.user
        if u.is_trainer and request.method not in ("GET", "HEAD", "OPTIONS"):
            if not u.trainer_profile.has_perm("checkins.edit_forms"):
                raise PermissionDenied("Your access does not include editing forms. Ask Vimal for more access.")

    def get_queryset(self):
        # A client's own copies (Client profile → Forms) are not library forms.
        qs = Form.objects.exclude(status=Form.Status.CLIENT).annotate(
            n_questions=Count("questions", filter=Q(questions__is_removed=False)))
        p = self.request.query_params
        if self.action == "list":
            qs = qs.filter(status="archived") if p.get("tab") == "archived" else qs.exclude(status="archived")
            if p.get("type"):
                qs = qs.filter(type=p["type"])
        if self.action in ("retrieve", "questions"):
            qs = qs.prefetch_related("questions")
        return qs

    def get_serializer_class(self):
        return FormDetailSerializer if self.action in ("retrieve", "questions") else FormRowSerializer

    def get_serializer_context(self):
        ctx = super().get_serializer_context()
        if self.action in ("list", "retrieve", "duplicate"):
            import uuid

            ctx["senders"] = {uuid.UUID(str(k)): v for k, v in _senders().items()}
            ctx["live"] = library.live_ids()
        return ctx

    def retrieve(self, request, *args, **kwargs):
        """The builder: the form (its draft questions when it has one), how it is sent and Answers so far."""
        f = self.get_object()
        ctx = self.get_serializer_context()
        data = FormDetailSerializer(f, context=ctx).data
        data["stats"] = library.form_stats(f, request.user, ctx["live"])
        data["answered"] = {str(k): v for k, v in library.answer_counts(f).items()}
        return Response(data)

    @action(detail=False)
    def counts(self, request):
        qs = Form.objects.exclude(status__in=["archived", Form.Status.CLIENT])
        by = dict(qs.values_list("type").annotate(n=Count("id")))
        return Response({"all": qs.count(), "archived": Form.objects.filter(status="archived").count(), **by})

    def create(self, request, *args, **kwargs):
        s = FormCreateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = s.validated_data
        with transaction.atomic():
            f = Form.objects.create(name=" ".join(d["name"].split()), type=d["type"], created_by=request.user)
            if d["start"] == "template":
                Question.objects.bulk_create([Question(form=f, order=i, **q)
                                              for i, q in enumerate(TEMPLATES[d["type"]])])
        activity_log("created a form", "checkin", actor=request.user, target=f, target_label=f.name)
        return Response(FormDetailSerializer(Form.objects.prefetch_related("questions").get(id=f.id)).data,
                        status=201)

    @action(detail=True, methods=["get", "put"])
    def questions(self, request, pk=None):
        """The builder saves the whole question list (ids keep old answers linked)."""
        f = self.get_object()
        if request.method == "PUT":
            s = QuestionsSerializer(data=request.data)
            s.is_valid(raise_exception=True)
            # a published form keeps the change as a draft until Publish (D-50)
            library.save_builder(f, [dict(q) for q in s.validated_data["questions"]])
            f = self.get_queryset().get(id=f.id)
        return Response(FormDetailSerializer(f).data)

    @action(detail=True, methods=["post"])
    def publish(self, request, pk=None):
        f = self.get_object()
        if not library.shown_questions(f):
            raise serializers.ValidationError("Add at least one question first.")
        library.publish(f)
        activity_log("published a form", "checkin", actor=request.user, target=f, target_label=f.name)
        return Response(FormDetailSerializer(self.get_queryset().get(id=f.id)).data)

    @action(detail=True, methods=["post"])
    def draft(self, request, pk=None):
        """ "Move back to draft": start a draft of a published form; clients keep the live questions."""
        f = self.get_object()
        if f.status != Form.Status.PUBLISHED:
            raise serializers.ValidationError("Only a published form can go back to draft.")
        library.to_draft(f)
        return Response(FormDetailSerializer(self.get_queryset().get(id=f.id)).data)

    @action(detail=True, methods=["post"])
    def discard(self, request, pk=None):
        """Undo of "Move back to draft" (and of a draft's changes): back to the live questions."""
        f = self.get_object()
        library.discard_draft(f)
        return Response(FormDetailSerializer(self.get_queryset().get(id=f.id)).data)

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        src = self.get_object()
        with transaction.atomic():
            f = Form.objects.create(name=f"{src.name} (copy)"[:120], type=src.type, description=src.description,
                                   created_by=request.user)
            # the copy starts from what the builder shows (the draft when there is one)
            Question.objects.bulk_create([
                Question(form=f, order=i, profile_key=d.get("profile_key", ""),
                         **{k: d[k] for k in library.Q_FIELDS if k in d})
                for i, d in enumerate(library.shown_questions(src))])
        f = self.get_queryset().get(id=f.id)
        return Response(FormRowSerializer(f, context=self.get_serializer_context()).data, status=201)

    @action(detail=True, methods=["post"])
    def archive(self, request, pk=None):
        f = self.get_object()
        prev = f.status
        f.status = Form.Status.ARCHIVED
        f.save(update_fields=["status", "updated_at"])
        return Response({**FormRowSerializer(f).data, "previous_status": prev})

    @action(detail=True, methods=["post"])
    def unarchive(self, request, pk=None):
        f = Form.objects.get(pk=pk)
        f.status = request.data.get("status") if request.data.get("status") in ("draft", "published") else "draft"
        f.save(update_fields=["status", "updated_at"])
        return Response(FormRowSerializer(f).data)

    @action(detail=True)
    def answers(self, request, pk=None):
        """'See Riya's answers': latest submissions of this form, scoped to visible clients."""
        f = self.get_object()
        qs = (Submission.objects.filter(form=f, client__in=visible_clients(request.user))
              .select_related("client", "form").order_by("-created_at")[:50])
        return Response(SubmissionRowSerializer(qs, many=True).data)


# ---------------------------------------------------------------- review queue (staff)
class CheckinReviewViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """Trainer → Check-ins, dashboard 'Check-ins to review', client profile → Logs → check-ins."""

    permission_classes = [IsStaff]
    pagination_class = TimelineCursorPagination

    def get_queryset(self):
        u = self.request.user
        qs = (staff_submissions(u)
              .select_related("client", "form", "reviewed_by")
              .annotate(n_photos=Count("answers", filter=~Q(answers__photo="") & Q(answers__photo__isnull=False))))
        p = self.request.query_params
        # The tab only narrows the list; opening one (or reviewing it) works from any tab.
        tab = p.get("tab", "to_review") if self.action == "list" else "all"
        if tab == "to_review":
            qs = qs.filter(reviewed_at__isnull=True, form_type__in=REVIEW_TYPES)
        elif tab == "reviewed":
            qs = qs.filter(reviewed_at__isnull=False)
        kind = p.get("kind")
        if kind in ("weekly", "daily"):
            qs = qs.filter(form_type=kind)
        elif kind == "monthly":
            qs = qs.filter(form_type="survey")
        if p.get("client"):
            qs = qs.filter(client_id=p["client"])
        if p.get("search"):
            qs = qs.filter(client__full_name__icontains=p["search"].strip()[:60])
        if self.action == "retrieve":
            qs = qs.prefetch_related("answers__question")
        return qs

    def get_serializer_class(self):
        return SubmissionDetailSerializer if self.action == "retrieve" else SubmissionRowSerializer

    @action(detail=False)
    def counts(self, request):
        base = staff_submissions(request.user).filter(form_type__in=REVIEW_TYPES)
        waiting = review_queue(request.user)
        reviewed = base.filter(reviewed_at__isnull=False)

        def kinds(qs):
            """Check-ins page type chips: All types · Weekly · Daily · Monthly, for one tab."""
            by = dict(qs.values_list("form_type").annotate(n=Count("id")))
            return {"all": sum(by.values()), "weekly": by.get("weekly", 0), "daily": by.get("daily", 0),
                    "monthly": by.get("survey", 0)}

        oldest = waiting.order_by("created_at").values_list("created_at", flat=True).first()
        return Response({
            "to_review": waiting.count(),
            "over_48h": waiting.filter(created_at__lt=timezone.now() - timedelta(hours=48)).count(),
            "reviewed": reviewed.count(),
            "all": base.count(),
            "oldest": oldest,
            "kinds": {"to_review": kinds(waiting), "reviewed": kinds(reviewed), "all": kinds(base)},
        })

    def retrieve(self, request, *args, **kwargs):
        sub = self.get_object()
        data = SubmissionDetailSerializer(sub, context={"request": request}).data
        prev = (Submission.objects.filter(client=sub.client, form_type=sub.form_type, created_at__lt=sub.created_at)
                .prefetch_related("answers__question").order_by("-created_at").first())
        data["previous"] = SubmissionDetailSerializer(prev, context={"request": request}).data if prev else None
        cp = sub.client.client_profile
        from apps.clients.metrics import active_program

        pa = active_program(sub.client, sub.date)
        data["plan"] = {"name": pa.effective_program.name, "week": services.week_number(sub.client, sub.date)} \
            if pa else None
        data["trainer"] = cp.trainer.full_name if cp.trainer else None
        from .review import review_view

        data["review"] = review_view(sub)
        return Response(data)

    @action(detail=True, methods=["post"])
    def review(self, request, pk=None):
        sub = self.get_object()
        s = ReviewSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        services.review(sub, actor=request.user, reply=s.validated_data.get("reply", ""))
        return Response(SubmissionRowSerializer(sub).data)

    @action(detail=True, methods=["post"])
    def unreview(self, request, pk=None):
        sub = services.unreview(self.get_object())
        return Response(SubmissionRowSerializer(sub).data)


# Client profile → Forms tab: see client_forms.py.


class ClientProgressView(APIView):
    """Client profile → Progress tab (staff): weights, measurements, photo sets."""

    permission_classes = [IsStaff]

    def get(self, request, client_pk):
        client = _client_or_404(request.user, client_pk)
        if request.user.is_trainer and not request.user.trainer_profile.has_perm("checkins.photos"):
            photos = []
        else:
            shared = Prefetch("photos", queryset=ProgressPhoto.objects.filter(private=False))
            photos = [s for s in PhotoSetSerializer(PhotoSet.objects.filter(client=client).prefetch_related(shared),
                                                    many=True, context={"request": request}).data if s["photos"]]
        from .staff_logs import progress_extras

        return Response({
            "weights": WeightLogSerializer(WeightLog.objects.filter(client=client).order_by("date"), many=True).data,
            "measurements": MeasurementSerializer(Measurement.objects.filter(client=client).order_by("date"),
                                                  many=True).data,
            "photo_sets": photos,
            "photos_hidden": not photos and request.user.is_trainer and
            not request.user.trainer_profile.has_perm("checkins.photos"),
            **progress_extras(client),  # goal, start, measures, lifts (personal bests)
        })


class ClientCheckinLogView(APIView):
    """Client profile → Logs → Daily / Weekly check-ins (staff): `?kind=daily|weekly&range=&page=`. One row per
    day (daily) or per Sunday (weekly) of the range, the ones never sent included. Open one with `checkins/<id>/`."""

    permission_classes = [IsStaff]

    def get(self, request, client_pk):
        from apps.clients.metrics import resolve_range

        from .staff_logs import daily_rows, weekly_rows

        client = _client_or_404(request.user, client_pk)
        start, end = resolve_range(request.query_params, client)
        kind = request.query_params.get("kind", "daily")
        if kind not in ("daily", "weekly"):
            raise serializers.ValidationError({"kind": ["Use daily or weekly."]})
        rows = daily_rows if kind == "daily" else weekly_rows
        return Response(rows(client, start, end, request.query_params, request))


# ---------------------------------------------------------------- client app
def _data_url_file(item, name):
    import base64
    import binascii

    from django.core.files.base import ContentFile

    head, _, body = str(item).partition(",")
    ext = {"image/png": "png", "image/webp": "webp"}.get(head[5:].split(";")[0], "jpg")
    if not head.startswith("data:image/") or not body:
        raise serializers.ValidationError({"photos": ["Send each photo as an image."]})
    try:
        raw = base64.b64decode(body, validate=True)
    except (binascii.Error, ValueError):
        raise serializers.ValidationError({"photos": ["Send each photo as an image."]})
    return ContentFile(raw, name=f"{name}.{ext}")


class MyCheckinsView(APIView):
    """Check-ins page: the daily and weekly cards, the numbers on top, and past check-ins (weekly or daily,
    missed ones included), paged with `before=YYYY-MM-DD`."""

    permission_classes = [IsClient]

    def get(self, request):
        from django.utils.dateparse import parse_date

        from .client_page import checkins_page

        tab = request.query_params.get("tab", "weekly")
        if tab not in ("weekly", "daily"):
            raise serializers.ValidationError({"tab": ["Use weekly or daily."]})
        before = parse_date(request.query_params.get("before") or "") if request.query_params.get("before") else None
        day = parse_date(request.query_params.get("day") or "") if request.query_params.get("day") else None
        data = checkins_page(request.user, tab, before, request=request, day=day)
        from .client_page import form_cards

        data["forms"] = form_cards(request.user)
        return Response(data)


class MyFormView(APIView):
    """A form the coach sent: its questions to fill, or what was sent (boards ClientForm / ClientFormWeb)."""

    permission_classes = [IsClient]

    def get(self, request, pk):
        from .client_page import form_request

        req = get_object_or_404(FormRequest.objects.select_related("form", "sent_by"), id=pk, client=request.user)
        return Response(form_request(request.user, req, request))


class MySubmissionViewSet(mixins.RetrieveModelMixin, mixins.CreateModelMixin, mixins.DestroyModelMixin,
                          viewsets.GenericViewSet):
    """Send a check-in or a requested form; Edit answers; View what you sent."""

    permission_classes = [IsClient]
    parser_classes = [MultiPartParser, FormParser, JSONParser]
    serializer_class = SubmissionDetailSerializer

    def get_queryset(self):
        return Submission.objects.filter(client=self.request.user).prefetch_related("answers__question")

    @staticmethod
    def _payload(request):
        answers = request.data.get("answers") or {}
        if isinstance(answers, str):
            try:
                answers = json.loads(answers)
            except ValueError:
                raise serializers.ValidationError({"answers": ["Send answers as JSON."]})
        files = {}
        for key in request.FILES:
            if key.startswith("photo_"):
                files[key[6:]] = request.FILES.getlist(key)
        # The app's offline outbox sends photos as data URLs: {"<question id>": ["data:image/jpeg;base64,…"]}.
        photos = request.data.get("photos") or {}
        if isinstance(photos, dict):
            for qid, items in photos.items():
                if isinstance(items, dict):  # {"front": …, "side": …} — one photo for each named slot
                    items = [(k, v) for k, v in items.items() if v][:6]
                else:  # a list fills the slots in order
                    items = [(None, v) for v in (items or [])[:6]]
                for n, (slot, item) in enumerate(items):
                    f = _data_url_file(item, "photo" if slot is None else str(slot)[:20].replace("/", "-"))
                    f.pose = slot
                    files.setdefault(str(qid), []).append(f)
        return answers, files

    def create(self, request):
        u = request.user
        req = None
        if request.data.get("request"):
            req = get_object_or_404(FormRequest, id=request.data["request"], client=u)
            if req.filled_at:
                raise serializers.ValidationError("You sent this form already.")
            form = req.form
        else:
            form = get_object_or_404(Form, id=request.data.get("form"), status="published",
                                     type__in=["weekly", "daily"])
        from apps.common.utils import sync_day

        from . import schedule

        if form.type == "daily":
            # A day's daily check-in stays open until the end of the next day (E27).
            day = sync_day(request.data.get("date"), back_days=1)
            if Submission.objects.filter(client=u, form_type="daily", date=day).exists():
                raise serializers.ValidationError("You sent this day's check-in. Use Edit answers to change it.")
        elif form.type == "weekly":
            # Only while it is open: from its day for the admin's number of days (Probid 29 Dec, default Sunday and
            # Monday), also when the coach sent it with "Send now". Stored on the due date of the one shown (E23).
            # Sent later from the offline outbox: the time it was filled in counts (at most 2 days back).
            at = timezone.now()
            if request.data.get("logged_at"):
                from apps.common.utils import sync_time

                at = max(sync_time(request.data["logged_at"]), at - timedelta(days=2))
            cur = schedule.current(u, now=at)
            if not cur["open"]:
                from apps.common.utils import dfmt

                when = timezone.localtime(cur["opens_at"])
                raise serializers.ValidationError(
                    f"Your weekly check-in opens {dfmt(when, '%a, %-d %b')}"
                    + ("" if when.hour == 0 and when.minute == 0 else f", {schedule.clock(when.time())}") + ".")
            day = cur["due"]
        else:
            day = sync_day(request.data.get("date"), back_days=2)
        answers, files = self._payload(request)
        sub = services.submit(u, form, answers, files, request_obj=req, note=request.data.get("note", "") or "",
                              day=day)
        if request.data.get("logged_at"):  # sent from the outbox later: keep the time it was filled in
            from apps.common.utils import sync_time

            Submission.objects.filter(id=sub.id).update(created_at=sync_time(request.data["logged_at"]))
        data = SubmissionDetailSerializer(self.get_queryset().get(id=sub.id), context={"request": request}).data
        data["streak"] = services.streak(u, "daily") if form.type == "daily" else None
        return Response(data, status=201)

    def partial_update(self, request, pk=None):
        sub = get_object_or_404(self.get_queryset(), pk=pk)
        # A daily check-in can be changed while its day is open, today or yesterday, like Food (Probid 2026-11-04).
        # A weekly one only on the day it was sent (it is stored on its due date).
        today = timezone.localdate()
        if sub.form_type == "daily":
            closed = sub.date < today - timedelta(days=1)
        else:
            closed = timezone.localtime(sub.created_at).date() != today
        if closed:
            raise serializers.ValidationError("A check-in can be changed only on the day it was sent.")
        answers, files = self._payload(request)
        note = request.data.get("note", (sub.metrics or {}).get("note", "")) or ""
        services.submit(request.user, sub.form, answers, files, submission=sub, note=note)
        return Response(SubmissionDetailSerializer(self.get_queryset().get(id=sub.id),
                                                   context={"request": request}).data)


    def destroy(self, request, pk=None):
        """Undo on the "check-in sent" toast: only a check-in your coach has not opened yet, sent today."""
        sub = get_object_or_404(self.get_queryset(), pk=pk)
        if sub.reviewed_at or sub.created_at < timezone.now() - timedelta(hours=24):
            raise serializers.ValidationError("Your coach already has this check-in. Use Edit answers instead.")
        PhotoSet.objects.filter(submission=sub).delete()
        if sub.request_id:  # a form the coach sent goes back to "To fill"
            FormRequest.objects.filter(id=sub.request_id).update(filled_at=None)
        # The coach's "sent their check-in" bell row goes too (it would open a check-in that is gone).
        from apps.notifications.models import Notification
        from apps.notifications.realtime import send_to_user
        from apps.notifications.services import unread_count

        staff = list(Notification.objects.filter(event="checkin_submitted", data__submission=str(sub.id))
                     .values_list("recipient_id", flat=True))
        Notification.objects.filter(event="checkin_submitted", data__submission=str(sub.id)).delete()
        sub.delete()
        for uid in set(staff):
            transaction.on_commit(lambda uid=uid: send_to_user(uid, "unread", {"count": unread_count(uid)}))
        return Response(status=status.HTTP_204_NO_CONTENT)


class MyProgressView(APIView):
    """Progress tab: goal, every weigh-in (the app filters 4 wk / 12 wk / 6 mo / All), measurements, lifts,
    adherence by week, photo sets."""

    permission_classes = [IsClient]

    def get(self, request):
        from .progress import progress_page

        return Response(progress_page(request.user, request))


class MyHistoryView(APIView):
    """Progress → History: every day's logs, newest first. ?range=week|month|3months &type=workout|meal|checkin|
    weight &offset= &limit= (days, max 31)."""

    permission_classes = [IsClient]

    def get(self, request):
        from .progress import HISTORY_RANGES, HISTORY_TYPES, history

        q = request.query_params
        rng = q.get("range", "week")
        if rng not in HISTORY_RANGES:
            raise serializers.ValidationError({"range": ["Use week, month or 3months."]})
        kind = q.get("type") or None
        if kind and kind not in HISTORY_TYPES:
            raise serializers.ValidationError({"type": ["Use workout, meal, checkin or weight."]})
        try:
            offset, limit = max(0, int(q.get("offset", 0))), min(31, max(1, int(q.get("limit", 7))))
        except ValueError:
            raise serializers.ValidationError({"offset": ["Send numbers."]})
        return Response(history(request.user, rng=rng, kind=kind, offset=offset, limit=limit))


class MyWeightViewSet(mixins.ListModelMixin, mixins.CreateModelMixin, mixins.DestroyModelMixin,
                      viewsets.GenericViewSet):
    permission_classes = [IsClient]
    serializer_class = WeightLogSerializer
    pagination_class = None

    def get_queryset(self):
        return WeightLog.objects.filter(client=self.request.user)

    def create(self, request):
        s = WeightLogSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        if s.validated_data["date"] > timezone.localdate():
            raise serializers.ValidationError({"date": ["Pick today or an earlier day."]})
        day = s.validated_data["date"]
        old = WeightLog.objects.filter(client=request.user, date=day).values_list("weight_kg", flat=True).first()
        w, _ = WeightLog.objects.update_or_create(client=request.user, date=day,
                                                  defaults={"weight_kg": s.validated_data["weight_kg"]})
        services.log_body_change(request.user, day, "your weight", {"weight": old} if old is not None else {},
                                 {"weight": w.weight_kg})
        latest = self.get_queryset().order_by("-date").first()
        cp = request.user.client_profile
        cp.current_weight_kg = latest.weight_kg
        cp.save(update_fields=["current_weight_kg"])
        return Response(WeightLogSerializer(w).data, status=201)


class MyMeasurementViewSet(MyWeightViewSet):
    serializer_class = MeasurementSerializer

    def get_queryset(self):
        return Measurement.objects.filter(client=self.request.user)

    def create(self, request):
        """Log measurements sheet: adds to the day's row (a null takes that one off; an empty row is deleted)."""
        s = MeasurementSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        day = s.validated_data["date"]
        if day > timezone.localdate():
            raise serializers.ValidationError({"date": ["Pick today or an earlier day."]})
        # One entry per period: a log while this period's entry exists changes that entry.
        open_ = services.measure_entry(request.user, day)
        day = open_.date if open_ else day
        old = open_.values if open_ else {}
        m = services.save_measures(request.user, day, s.validated_data["values"])
        services.log_body_change(request.user, day, "measurements", old, m.values if m else {})
        if m is None:
            return Response(status=status.HTTP_204_NO_CONTENT)
        return Response(MeasurementSerializer(m).data, status=201)


class MyPhotoView(APIView):
    """Add photos sheet: one pose into today's set (a file, or a data URL so it can wait in the offline outbox).
    A pose already in today's set is replaced; the answer says so (`replaced`)."""

    permission_classes = [IsClient]
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def post(self, request):
        from apps.common.utils import data_url_file

        data = request.data
        image = request.FILES.get("image")
        if image is None and isinstance(data.get("image"), str) and data["image"]:
            image = data_url_file(data["image"], data.get("pose") or "photo", field="image")
        if image is None:
            raise serializers.ValidationError({"image": ["Take or choose a photo first — Then save it to today's "
                                                         "set"]})
        s = ProgressPhotoSerializer(data={"pose": data.get("pose"), "image": image})
        s.is_valid(raise_exception=True)
        day = timezone.localdate()
        replaced = ProgressPhoto.objects.filter(photo_set__client=request.user, photo_set__date=day,
                                                photo_set__submission=None, pose=s.validated_data["pose"]).exists()
        p = services.save_photo(request.user, pose=s.validated_data["pose"], image=s.validated_data["image"],
                                label="Added by you")
        out = ProgressPhotoSerializer(p, context={"request": request}).data
        return Response({**out, "replaced": replaced, "set": str(p.photo_set_id)}, status=201)

    def delete(self, request):
        pid = request.query_params.get("id")
        p = get_object_or_404(ProgressPhoto.objects.select_related("photo_set"), id=pid, photo_set__client=request.user)
        # Her own photos change on the day they were added only; check-in photos only through the check-in
        # (Probid 2026-10-30).
        if p.photo_set.submission_id or p.photo_set.date != timezone.localdate():
            raise serializers.ValidationError({"id": ["Photos can be changed only on the day they were added."]})
        set_ = p.photo_set
        p.delete()
        if not set_.photos.exists():
            set_.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
