from apps.common import units
from django.db.models import Count
from rest_framework import serializers

from .models import (
    Equipment,
    Exercise,
    Level,
    LogType,
    Muscle,
    Program,
    ProgramAssignment,
    ProgramDay,
    ProgramExercise,
    ProgramWeek,
    SetLog,
    SetType,
    WorkoutLog,
)

ALSO_LEVELS = {"light", "strong"}


def _clean_lines(lines, field, max_items=20):
    out = [" ".join(str(x).split()) for x in (lines or [])]
    out = [x for x in out if x]
    if len(out) > max_items:
        raise serializers.ValidationError({field: [f"Keep it to {max_items} lines."]})
    return out


def exercise_perm(user):
    """Vimal, or a trainer with "Add custom exercises" (training.custom_exercises)."""
    if user.is_admin:
        return True
    return bool(user.is_trainer and user.trainer_profile.has_perm("training.custom_exercises"))


def youtube_thumb(url):
    """https://youtu.be/<id>, youtube.com/watch?v=<id> or /shorts/<id> → the video's still image."""
    import re

    m = re.search(r"(?:youtu\.be/|v=|/shorts/|/embed/)([A-Za-z0-9_-]{11})", url or "")
    return f"https://img.youtube.com/vi/{m.group(1)}/mqdefault.jpg" if m else None


class ExerciseSerializer(serializers.ModelSerializer):
    programs = serializers.IntegerField(read_only=True, source="n_programs", default=0)
    video_title = serializers.CharField(source="video.title", read_only=True, default=None)
    source = serializers.SerializerMethodField()
    thumb = serializers.SerializerMethodField()
    media = serializers.SerializerMethodField()
    cover_image = serializers.SerializerMethodField()
    can_edit = serializers.SerializerMethodField()
    # empty lines are dropped in validate()
    how_to = serializers.ListField(child=serializers.CharField(max_length=300, allow_blank=True), required=False)
    form_cues = serializers.ListField(child=serializers.CharField(max_length=300, allow_blank=True), required=False)

    class Meta:
        model = Exercise
        fields = ["id", "name", "muscle_group", "primary_muscle", "also_works", "equipment", "level", "is_builtin",
                  "source", "video", "video_title", "youtube_url", "thumb", "media", "cover_at_seconds", "cover_image", "cover_frame",
                  "how_to", "form_cues", "log_type", "default_sets", "default_reps", "default_rest_seconds",
                  "default_rpe", "default_tempo", "duplicated_from", "programs", "can_edit", "created_at", "updated_at",
                  "dataset_id", "credit", "gif_url"]
        # GIF link and credit come from the exercise form too (tracker 71a)
        read_only_fields = ["is_builtin", "duplicated_from", "dataset_id"]

    def _url(self, f):
        req = self.context.get("request")
        return req.build_absolute_uri(f.url) if req else f.url

    def get_cover_image(self, obj):
        return self._url(obj.cover_image) if obj.cover_image else None

    def get_can_edit(self, obj):
        """Built-in exercises never change (Duplicate to edit); custom ones need "Add custom exercises"."""
        user = getattr(self.context.get("request"), "user", None)
        return bool(user and not obj.is_builtin and exercise_perm(user))

    def get_source(self, obj):
        return "builtin" if obj.is_builtin else "custom"

    def get_media(self, obj):
        """The video or picture the guide shows (null: none uploaded; a YouTube link stays in youtube_url)."""
        from apps.content.library import media_of

        m = media_of(obj.video, self.context.get("request"))
        if m is None and obj.gif_url:  # the dataset's animation (only set once licensed)
            m = {"id": "", "kind": "image", "url": obj.gif_url, "title": obj.name, "cover": "", "duration": 0}
        return m

    def get_thumb(self, obj):
        """Picture for the exercise tile: an uploaded cover, else the chosen video frame, else the video's cover, else
        the video's first frame, else the YouTube still, else none (icon)."""
        from .frames import first_frame, key_url

        if obj.cover_image:
            return self._url(obj.cover_image)
        frame = key_url(obj.cover_frame, self.context.get("request"))
        if frame:
            return frame
        v = obj.video
        if v and v.kind == "image" and v.file:
            req = self.context.get("request")
            return req.build_absolute_uri(v.file.url) if req else v.file.url
        if v and v.cover:
            req = self.context.get("request")
            return req.build_absolute_uri(v.cover.url) if req else v.cover.url
        if v and v.kind == "video" and v.file:
            frame = first_frame(v, self.context.get("request"))
            if frame:
                return frame
        return youtube_thumb(obj.youtube_url or (v.youtube_url if v else ""))

    def validate_cover_frame(self, v):
        from .frames import KEY_RE

        v = (v or "").strip()
        if v and not KEY_RE.match(v):
            raise serializers.ValidationError("Pick one of the frames.")
        return v

    def validate_name(self, v):
        v = " ".join(v.split())
        if len(v) < 2:
            raise serializers.ValidationError("Enter the exercise name.")
        return v

    def validate_gif_url(self, v):
        v = (v or "").strip()
        if v and not v.lower().startswith(("https://", "http://")):
            raise serializers.ValidationError("Paste a web link to the GIF (https://…).")
        return v

    def validate_credit(self, v):
        return " ".join((v or "").split())[:120]

    def validate_also_works(self, v):
        if not isinstance(v, list) or len(v) > 8:
            raise serializers.ValidationError("Up to 8 muscles.")
        out = []
        for row in v:
            if not isinstance(row, dict) or not str(row.get("muscle", "")).strip():
                raise serializers.ValidationError("Each row needs a muscle.")
            level = row.get("level", "light")
            if level not in ALSO_LEVELS:
                raise serializers.ValidationError("Level is light or strong.")
            item = {"muscle": str(row["muscle"]).strip()[:40], "level": level}
            note = " ".join(str(row.get("note") or "").split())[:80]
            if note:
                item["note"] = note  # "Straighten the arms at the top" (Muscles tab)
            out.append(item)
        names = [x["muscle"].lower() for x in out]
        if len(set(names)) != len(names):
            raise serializers.ValidationError("Each muscle once.")
        return out

    def validate(self, attrs):
        for f in ("how_to", "form_cues"):
            if f in attrs:
                attrs[f] = _clean_lines(attrs[f], f)
        if self.instance is not None and self.instance.is_builtin:
            raise serializers.ValidationError("Built-in exercises can't be edited. Use Duplicate to edit.")
        return attrs


class ExerciseMiniSerializer(serializers.ModelSerializer):
    class Meta:
        model = Exercise
        fields = ["id", "name", "muscle_group", "primary_muscle", "also_works", "equipment", "level", "log_type",
                  "default_sets", "default_reps", "default_rest_seconds", "default_rpe", "default_tempo", "video",
                  "youtube_url", "how_to", "form_cues"]


# ---------------------------------------------------------------- program tree
class ProgramExerciseSerializer(serializers.ModelSerializer):
    # null = a row added in the builder that is not saved yet (D-81: `"id": null` answered 400 "Could not save the plan")
    id = serializers.IntegerField(required=False, allow_null=True)
    exercise_detail = ExerciseMiniSerializer(source="exercise", read_only=True)
    edited = serializers.SerializerMethodField()
    # tracker Q5: up to 4 alternative exercises (ids in, ids + mini details out)
    alternatives = serializers.ListField(child=serializers.UUIDField(), required=False, max_length=4)
    alternatives_detail = serializers.SerializerMethodField()

    class Meta:
        model = ProgramExercise
        fields = ["id", "exercise", "exercise_detail", "order", "superset_group", "sets", "reps", "rpe",
                  "rest_seconds", "rest_warmup_seconds", "rest_drop_seconds", "rest_locked", "set_rests",
                  "alternatives", "alternatives_detail", "tempo", "target_weight_kg", "bpm_min", "bpm_max", "note",
                  "override", "edited", "circuit"]

    def validate_circuit(self, v):
        """Tracker P: {} or {key, name, rounds 1-12, rest_exercises 0-300 s, rest_rounds 0-600 s}."""
        if not v:
            return {}
        if not isinstance(v, dict):
            raise serializers.ValidationError("Send the circuit as an object.")
        key = str(v.get("key") or "").strip()[:4]
        if not key:
            raise serializers.ValidationError("A circuit needs a key.")

        def num(k, lo, hi, default):
            x = v.get(k, default)
            try:
                x = int(x)
            except (TypeError, ValueError):
                raise serializers.ValidationError({k: ["Enter a whole number."]})
            if not lo <= x <= hi:
                raise serializers.ValidationError({k: [f"Must be {lo} to {hi}."]})
            return x

        return {"key": key, "name": str(v.get("name") or "").strip()[:40] or "Circuit",
                "rounds": num("rounds", 1, 12, 3), "rest_exercises": num("rest_exercises", 0, 300, 0),
                "rest_rounds": num("rest_rounds", 0, 600, 60)}

    def get_alternatives_detail(self, obj):
        ids = [str(x) for x in (obj.alternatives or [])]
        if not ids:
            return []
        by = {str(e.id): e for e in Exercise.objects.filter(id__in=ids).select_related("video")}
        return [ExerciseMiniSerializer(by[i], context=self.context).data for i in ids if i in by]

    def validate_alternatives(self, v):
        ids = list(dict.fromkeys(str(x) for x in v))  # no repeats, order kept
        if len(ids) != Exercise.objects.filter(id__in=ids).count():
            raise serializers.ValidationError("Pick alternatives from the exercise library.")
        return ids

    def validate(self, attrs):
        lo, hi = attrs.get("bpm_min"), attrs.get("bpm_max")
        if lo is not None and hi is not None and lo > hi:
            raise serializers.ValidationError({"bpm_max": ["The top of the BPM range must not be below the bottom."]})
        circuit = attrs.get("circuit")
        if circuit:  # one set a round, never in a superset too
            attrs["sets"] = circuit["rounds"]
            attrs["superset_group"] = ""
        sets = attrs.get("sets", self.instance.sets if self.instance else 3)
        alts = attrs.get("alternatives")
        if alts and attrs.get("exercise") is not None and str(getattr(attrs["exercise"], "id", attrs["exercise"])) in alts:
            raise serializers.ValidationError({"alternatives": ["An exercise can't be its own alternative."]})
        rows = attrs.get("set_rests")
        if rows:  # a set that the plan no longer has keeps no rest of its own
            attrs["set_rests"] = [r for r in rows if r["set"] <= sets]
        return attrs

    def validate_set_rests(self, v):
        """[{"set": 1..12, "rest": 0..300 | null, "extra": 1..300 | null, "extra_label": "Walk"}], one row a set (M75)."""
        if not isinstance(v, list) or len(v) > 12:
            raise serializers.ValidationError("Up to 12 sets.")
        out, seen = [], set()
        for r in v:
            if not isinstance(r, dict) or set(r) - {"set", "rest", "extra", "extra_label"}:
                raise serializers.ValidationError("Each set has only set, rest, extra and extra_label.")
            n, rest, extra = r.get("set"), r.get("rest"), r.get("extra")
            if not isinstance(n, int) or isinstance(n, bool) or not 1 <= n <= 12 or n in seen:
                raise serializers.ValidationError("Set numbers are 1 to 12, each once.")
            for k, x, lo in (("rest", rest, 0), ("extra", extra, 1)):
                if x is not None and (not isinstance(x, int) or isinstance(x, bool) or not lo <= x <= 300):
                    raise serializers.ValidationError(f"Set {n}: {'rest' if k == 'rest' else 'the extra timer'} can be up to 5 min.")
            label = str(r.get("extra_label") or "").strip()
            if len(label) > 24:
                raise serializers.ValidationError(f"Set {n}: the extra timer name can be up to 24 letters.")
            if rest is None and extra is None:
                continue  # nothing of its own: the exercise's rest
            seen.add(n)
            out.append({"set": n, "rest": rest, "extra": extra, "extra_label": label if extra else ""})
        return sorted(out, key=lambda r: r["set"])

    def get_edited(self, obj):
        return bool(obj.override)

    def validate_override(self, v):
        allowed = {"name", "video", "youtube_url", "how_to", "form_cues"}
        if not isinstance(v, dict) or set(v) - allowed:
            raise serializers.ValidationError("Only name, video and steps can be changed for a program.")
        for f in ("how_to", "form_cues"):
            if f in v:
                v[f] = _clean_lines(v[f], f)
        return v

    def validate_reps(self, v):
        v = v.strip()
        if not v:
            raise serializers.ValidationError("Enter reps, e.g. 8–10, AMRAP, 45 s.")
        return v


class ProgramDaySerializer(serializers.ModelSerializer):
    id = serializers.IntegerField(required=False, allow_null=True)
    exercises = ProgramExerciseSerializer(many=True, required=False)

    class Meta:
        model = ProgramDay
        fields = ["id", "weekday", "name", "is_rest", "rest_note", "exercises"]


class ProgramWeekSerializer(serializers.ModelSerializer):
    id = serializers.IntegerField(required=False, allow_null=True)
    days = ProgramDaySerializer(many=True, required=False)

    class Meta:
        model = ProgramWeek
        fields = ["id", "number", "days"]


class ProgramCardSerializer(serializers.ModelSerializer):
    """Programs page card."""

    clients = serializers.SerializerMethodField()
    client_count = serializers.IntegerField(read_only=True, source="n_clients", default=0)
    week_pattern = serializers.SerializerMethodField()
    archived = serializers.SerializerMethodField()
    level_label = serializers.CharField(source="get_level_display", read_only=True)

    class Meta:
        model = Program
        fields = ["id", "name", "goal_line", "weeks", "days_per_week", "level", "level_label", "is_master",
                  "archived", "archived_at", "client_count", "clients", "week_pattern", "can_edit", "updated_at",
                  "created_at", "owner"]
        read_only_fields = ["archived_at", "is_master"]

    can_edit = serializers.SerializerMethodField()
    owner = serializers.SerializerMethodField()

    def get_archived(self, obj):
        return obj.archived_at is not None

    def get_owner(self, obj):
        """Who made it (card tag, builder line): the gym's own (Vimal / seeded), the viewer, or another trainer."""
        u = obj.created_by
        req = self.context.get("request")
        if u is None or u.is_admin:
            return {"kind": "gym", "name": "Gym", "label": "Gym program"}
        if req and u.id == req.user.id:
            return {"kind": "you", "name": "You", "label": "Made by you"}
        return {"kind": "trainer", "name": u.first_name or u.full_name, "label": f"Made by {u.full_name}"}

    def get_can_edit(self, obj):
        """Rename, days, archive, delete (D-39). False without a request (e.g. a background job)."""
        from .services import can_edit_program

        req = self.context.get("request")
        return bool(req and can_edit_program(req.user, obj))

    def get_clients(self, obj):
        rows = getattr(obj, "_preview_clients", None)
        if rows is None:
            qs = obj.assignments.filter(status="active").select_related("client").order_by("-created_at")
            req = self.context.get("request")
            if req and req.user.is_trainer:
                from apps.clients.services import visible_clients

                qs = qs.filter(client__in=visible_clients(req.user))
            rows = [a.client for a in qs[:3]]
        return [{"id": str(u.id), "initials": u.initials, "avatar_color": u.avatar_color, "full_name": u.full_name}
                for u in rows]

    def get_week_pattern(self, obj):
        """7 dots for week 1: true = training day."""
        days = getattr(obj, "_week1", None)
        if days is None:
            days = {d.weekday: not d.is_rest for d in ProgramDay.objects.filter(week__program=obj, week__number=1)}
        return [bool(days.get(i)) for i in range(7)]


class ProgramDetailSerializer(ProgramCardSerializer):
    program_weeks = ProgramWeekSerializer(many=True, read_only=True)

    class Meta(ProgramCardSerializer.Meta):
        fields = ProgramCardSerializer.Meta.fields + ["master", "program_weeks"]


class ProgramCreateSerializer(serializers.ModelSerializer):
    class Meta:
        model = Program
        fields = ["id", "name", "goal_line", "weeks", "days_per_week", "level"]

    def validate_name(self, v):
        v = " ".join(v.split())
        if len(v) < 2:
            raise serializers.ValidationError("Enter a program name.")
        return v

    def validate_weeks(self, v):
        if not 1 <= v <= 24:
            raise serializers.ValidationError("1 to 24 weeks.")
        return v


class StructureSerializer(serializers.Serializer):
    """The whole week/day/exercise tree, sent by the builder after each change (ids keep logs linked)."""

    weeks = ProgramWeekSerializer(many=True)

    def validate_weeks(self, weeks):
        nums = [w["number"] for w in weeks]
        if len(nums) != len(set(nums)) or not weeks or len(weeks) > 52:
            raise serializers.ValidationError("Weeks must be 1..N with no repeats.")
        for w in weeks:
            wd = [d["weekday"] for d in w.get("days", [])]
            if len(wd) != len(set(wd)) or any(x > 6 for x in wd):
                raise serializers.ValidationError(f"Week {w['number']} has the same day twice.")
            for d in w.get("days", []):
                if len(d.get("exercises", [])) > 30:
                    raise serializers.ValidationError("Up to 30 exercises a day.")
        return weeks


class AssignSerializer(serializers.Serializer):
    clients = serializers.ListField(child=serializers.UUIDField(), max_length=500)
    start_date = serializers.DateField(required=False, allow_null=True)
    when = serializers.ChoiceField(choices=["now", "after_current"], default="now")


class AssignmentSerializer(serializers.ModelSerializer):
    program_name = serializers.CharField(source="effective_program.name", read_only=True)
    weeks = serializers.IntegerField(source="effective_program.weeks", read_only=True)
    custom = serializers.SerializerMethodField()
    client = serializers.SerializerMethodField()
    master_name = serializers.CharField(source="program.name", read_only=True)
    days_per_week = serializers.IntegerField(source="effective_program.days_per_week", read_only=True)
    assigned_by = serializers.SerializerMethodField()
    week = serializers.SerializerMethodField()

    class Meta:
        model = ProgramAssignment
        fields = ["id", "client", "program", "custom_program", "program_name", "weeks", "custom", "start_date",
                  "end_date", "status", "end_reason", "created_at", "master_name", "days_per_week", "assigned_by", "week"]

    def get_assigned_by(self, obj):
        return obj.assigned_by.full_name if obj.assigned_by_id and obj.assigned_by else None

    def get_week(self, obj):
        """Week of the plan the client is on today (1-based, capped at the plan length); None before it starts."""
        from django.utils import timezone

        today = timezone.localdate()
        if obj.start_date > today:
            return None
        return min((today - obj.start_date).days // 7 + 1, obj.effective_program.weeks)

    def get_custom(self, obj):
        return obj.custom_program_id is not None

    def get_client(self, obj):
        u = obj.client
        return {"id": str(u.id), "full_name": u.full_name, "initials": u.initials, "avatar_color": u.avatar_color}


# ---------------------------------------------------------------- logging
class SetLogSerializer(serializers.ModelSerializer):
    volume = serializers.SerializerMethodField()
    exercise_name = serializers.CharField(source="exercise.name", read_only=True)
    log_type = serializers.CharField(source="exercise.log_type", read_only=True)
    bpm_target = serializers.SerializerMethodField()
    rest_coach = serializers.SerializerMethodField()

    class Meta:
        model = SetLog
        fields = ["id", "program_exercise", "exercise", "exercise_name", "log_type", "set_number", "weight_kg",
                  "reps", "seconds", "bpm", "rpe", "is_bodyweight", "is_warmup", "set_type", "done", "done_at",
                  "is_pr", "volume", "client_key", "bpm_target", "rest_seconds", "rest_planned", "rest_actual",
                  "rest_coach", "logged_on"]
        read_only_fields = ["is_pr", "done_at", "logged_on"]

    def get_rest_coach(self, obj):
        """The rest the coach planned after this set (by its type), so the coach sees when the client changed it:
        "2:00 → 1:00" (Probid 17 Nov). None when the set is not from the plan."""
        pe = obj.program_exercise if obj.program_exercise_id else None
        if pe is None:
            return None
        own = next((r for r in pe.set_rests or [] if r.get("set") == obj.set_number), None)
        if own and (own.get("rest") is not None or own.get("extra")):  # this set's own rest in the plan (M75)
            base = own["rest"] if own.get("rest") is not None else self._type_rest(pe, obj)
            return base + (own.get("extra") or 0)
        return self._type_rest(pe, obj)

    @staticmethod
    def _type_rest(pe, obj):
        if obj.set_type == "warmup" or obj.is_warmup:
            return pe.rest_warmup_seconds if pe.rest_warmup_seconds is not None else pe.rest_seconds
        if obj.set_type == "drop":
            return pe.rest_drop_seconds if pe.rest_drop_seconds is not None else pe.rest_seconds
        return pe.rest_seconds

    def get_bpm_target(self, obj):
        """Cardio: the coach's heart-rate range for this exercise, so target and actual show side by side."""
        if obj.exercise.log_type != "distance" or not obj.program_exercise_id:
            return None
        pe = obj.program_exercise
        return [pe.bpm_min, pe.bpm_max] if pe and (pe.bpm_min or pe.bpm_max) else None

    def get_volume(self, obj):
        """Bodyweight sets count the client's weight that day (+ added load); see `apps.common.calc.set_volume`."""
        from apps.common.calc import set_volume

        from .services import body_weights

        body = None
        if obj.is_bodyweight and obj.done and obj.reps and not obj.is_warmup and obj.workout_id:
            w = obj.workout
            cache = self.context.setdefault("_body_weights", {}) if isinstance(self.context, dict) else {}
            if w.client_id not in cache:
                cache[w.client_id] = body_weights(w.client_id)
            body = cache[w.client_id](w.date)
        return set_volume(obj, body)


class WorkoutLogSerializer(serializers.ModelSerializer):
    sets = SetLogSerializer(many=True, read_only=True)
    form_videos = serializers.SerializerMethodField()
    edits = serializers.SerializerMethodField()
    body_kg = serializers.SerializerMethodField()
    extra_exercises = serializers.SerializerMethodField()
    circuits = serializers.SerializerMethodField()

    class Meta:
        model = WorkoutLog
        fields = ["for_date", "id", "assignment", "program_day", "name", "date", "status", "started_at", "finished_at",
                  "duration_seconds", "time_breakdown", "effort", "note", "sets_done", "sets_planned", "auto_saved",
                  "paused_at", "reopened_at", "segments", "sets", "form_videos", "edits", "body_kg", "skipped",
                  "extra_exercises", "circuits", "order", "part_of", "remaining", "parts"]
        read_only_fields = ["for_date", "part_of", "status", "finished_at", "sets_done", "sets_planned", "auto_saved", "assignment",
                            "started_at", "paused_at", "reopened_at", "segments", "skipped", "order"]

    part_of = serializers.SerializerMethodField()
    remaining = serializers.SerializerMethodField()
    parts = serializers.SerializerMethodField()

    def get_part_of(self, obj):
        """The rest of an earlier workout, done later (Probid 23 Dec): which one and when it was done."""
        p = obj.part_of
        return {"id": str(p.id), "name": p.name, "date": p.date, "for_date": p.for_date} if p else None

    def get_remaining(self, obj):
        """Edit workout → "Remaining" (Probid 23 Dec): planned exercises not logged yet, and if they can be logged
        now (this week, nothing running)."""
        from . import services

        rows = services.left_exercises(obj)
        return {"exercises": [{"program_exercise": e.id, "exercise": str(e.exercise_id), "name": e.exercise.name,
                               "sets": e.sets} for e in rows],
                "can_log": services.can_log_left(obj) if rows else False}

    def get_parts(self, obj):
        """The rest of this workout logged later, each its own log: when, and how many exercises."""
        if obj.part_of_id:
            return []
        # each exercise with its sets and best set, like a History card (Probid 23 Dec: "pura show karo")
        return [{"id": str(w.id), "date": w.date, "sets_done": w.sets_done,
                 "exercises": len({s.exercise_id for s in w.sets.all() if s.done}),
                 "summary": WorkoutRowSerializer(w, context=self.context).data["summary"]}
                for w in obj.parts.filter(status="completed").prefetch_related("sets__exercise")
                .order_by("date", "started_at")]

    def get_circuits(self, obj):
        """Tracker P: the day's circuits round by round (done, time), for history and the coach."""
        from . import services
        return services.circuit_rounds(obj)

    def get_extra_exercises(self, obj):
        """Exercises the client added on top of the plan (Probid 30 Nov): their sets have no program exercise."""
        if not obj.program_day_id:
            return []
        planned = set(obj.program_day.exercises.values_list("exercise_id", flat=True)) if obj.program_day else set()
        seen, out = set(), []
        for s in obj.sets.all():
            if s.program_exercise_id is None and s.exercise_id not in seen and s.exercise_id not in planned:
                seen.add(s.exercise_id)
                out.append(ExerciseSerializer(s.exercise, context=self.context).data)
        return out

    def get_form_videos(self, obj):
        return [form_video_json(v, self.context.get("request")) for v in obj.form_videos.select_related("exercise")]

    def get_body_kg(self, obj):
        """Body weight on the workout day, for "BW (72 kg)" on bodyweight sets (tracker I57); None without them."""
        from .services import body_weights

        if not any(st.is_bodyweight for st in obj.sets.all()):
            return None
        return body_weights(obj.client_id)(obj.date)

    def get_edits(self, obj):
        """Every "Edit workout" save, oldest first: when, by whom and what changed (H56). The old values stay on the
        server (`WorkoutEdit.before`) and are not sent here."""
        return [{"number": e.number, "edited_at": e.edited_at, "by": e.by.full_name if e.by else "",
                 "changes": e.changes} for e in obj.edits.select_related("by")]


def form_video_json(v, request=None):
    url = v.file.url if v.file else None
    if url and request:
        url = request.build_absolute_uri(url)
    return {"id": v.id, "exercise": str(v.exercise_id), "exercise_name": v.exercise.name, "set_number": v.set_number,
            "url": url, "duration_seconds": v.duration_seconds, "note": v.note, "created_at": v.created_at}


class WorkoutRowSerializer(serializers.ModelSerializer):
    """Past workouts row: "45 min · 6 exercises · 19 sets" and a PR flag."""

    exercises = serializers.SerializerMethodField()
    has_pr = serializers.SerializerMethodField()

    class Meta:
        model = WorkoutLog
        fields = ["for_date", "id", "name", "date", "status", "duration_seconds", "effort", "sets_done", "sets_planned",
                  "started_at", "finished_at", "note", "program_day", "exercises", "has_pr", "edited", "prs",
                  "volume", "summary", "part_of"]

    edited = serializers.SerializerMethodField()
    prs = serializers.SerializerMethodField()
    volume = serializers.SerializerMethodField()
    summary = serializers.SerializerMethodField()

    def get_prs(self, obj):
        return sum(1 for s in self._sets(obj) if s.done and s.is_pr)

    def get_volume(self, obj):
        """kg lifted (done working sets), bodyweight sets with the body weight of that day, like the detail."""
        from apps.common.calc import set_volume

        from .services import body_weights

        sets = [s for s in self._sets(obj) if s.done]
        body = None
        if any(s.is_bodyweight for s in sets):
            cache = self.context.setdefault("_body_weights", {}) if isinstance(self.context, dict) else {}
            if obj.client_id not in cache:
                cache[obj.client_id] = body_weights(obj.client_id)
            body = cache[obj.client_id](obj.date)
        return round(sum(set_volume(s, body if s.is_bodyweight else None) for s in sets))

    def get_summary(self, obj):
        """History card (Strong): per exercise in the order done, the sets and the best set
        [{name, sets, best}] where best is the heaviest working set ("55 kg × 5", "BW × 12", "45 s", "20 min")."""
        order, by = [], {}
        for s in sorted(self._sets(obj), key=lambda x: (x.done_at or obj.finished_at or obj.started_at, x.set_number)):
            if not s.done:
                continue
            if s.exercise_id not in by:
                order.append(s.exercise_id)
                by[s.exercise_id] = []
            by[s.exercise_id].append(s)
        out = []
        for ex in order:
            ss = by[ex]
            work = [s for s in ss if not s.is_warmup] or ss
            e = ss[0].exercise
            if e.log_type == "distance":
                b = max(work, key=lambda s: s.seconds or 0)
                best = f"{round((b.seconds or 0) / 60)} min" + (f" · {b.bpm} bpm" if b.bpm else "")
            elif e.log_type == "time":
                b = max(work, key=lambda s: s.seconds or 0)
                best = f"{b.seconds or 0} s"
            else:
                b = max(work, key=lambda s: (float(s.weight_kg or 0), s.reps or 0))
                w = float(b.weight_kg or 0)
                kg = units.w(abs(w), 2, unit=False)
                load = ("BW" if not w else (f"BW+{kg}" if w > 0 else f"BW−{kg}")) if b.is_bodyweight else units.w(w, 2)
                best = f"{load} × {b.reps or 0}"
            out.append({"name": e.name, "sets": len(ss), "best": best})
        return out

    def get_edited(self, obj):
        """How many times the client edited it after finishing (0 = never)."""
        n = getattr(obj, "edit_count", None)
        return n if n is not None else obj.edits.count()

    def _sets(self, obj):
        cache = getattr(obj, "_prefetched_objects_cache", {})
        return cache["sets"] if "sets" in cache else list(obj.sets.all())

    def get_exercises(self, obj):
        return len({s.exercise_id for s in self._sets(obj) if s.done})

    def get_has_pr(self, obj):
        return any(s.is_pr for s in self._sets(obj))


class FinishSerializer(serializers.Serializer):
    effort = serializers.IntegerField(min_value=1, max_value=10, required=False, allow_null=True)
    note = serializers.CharField(max_length=2000, required=False, allow_blank=True)
    duration_seconds = serializers.IntegerField(min_value=0, max_value=24 * 3600, required=False)
    time_breakdown = serializers.DictField(child=serializers.IntegerField(min_value=0), required=False)


class StateSetSerializer(serializers.Serializer):
    """One set in 'save the workout as it is now' (`PUT me/workouts/<id>/state/`)."""

    id = serializers.IntegerField(required=False, allow_null=True)
    key = serializers.CharField(max_length=40, required=False, allow_blank=True)
    exercise = serializers.PrimaryKeyRelatedField(queryset=Exercise.objects.all())
    program_exercise = serializers.IntegerField(required=False, allow_null=True)
    set_number = serializers.IntegerField(min_value=1, max_value=50)
    weight_kg = serializers.DecimalField(max_digits=6, decimal_places=2, required=False, allow_null=True,
                                         min_value=-200, max_value=1000)
    reps = serializers.IntegerField(min_value=0, max_value=1000, required=False, allow_null=True)
    seconds = serializers.IntegerField(min_value=0, max_value=24 * 3600, required=False, allow_null=True)
    bpm = serializers.IntegerField(min_value=30, max_value=250, required=False, allow_null=True)
    rpe = serializers.DecimalField(max_digits=3, decimal_places=1, required=False, allow_null=True,
                                   min_value=1, max_value=10)
    is_bodyweight = serializers.BooleanField(default=False)
    is_warmup = serializers.BooleanField(default=False)
    # normal | warmup | drop | failure. An app from before set types sends only is_warmup.
    set_type = serializers.ChoiceField(choices=SetType.choices, required=False)
    # rest: this set's own timer (null = the exercise's), what the timer was set to, what the client really rested
    rest_seconds = serializers.IntegerField(min_value=0, max_value=900, required=False, allow_null=True)
    rest_planned = serializers.IntegerField(min_value=0, max_value=900, required=False, allow_null=True)
    rest_actual = serializers.IntegerField(min_value=0, max_value=24 * 3600, required=False, allow_null=True)

    def validate(self, attrs):
        if not attrs.get("set_type"):
            attrs["set_type"] = SetType.WARMUP if attrs.get("is_warmup") else SetType.NORMAL
        attrs["is_warmup"] = attrs["set_type"] == SetType.WARMUP
        return attrs
    done = serializers.BooleanField(default=False)
    done_at = serializers.DateTimeField(required=False, allow_null=True)


class SkipSerializer(serializers.Serializer):
    """One skipped exercise: why, and what it was swapped for (none = just skipped)."""

    exercise = serializers.UUIDField()
    program_exercise = serializers.IntegerField(required=False, allow_null=True)
    reason = serializers.CharField(max_length=200, allow_blank=True, required=False, default="")
    replaced_by = serializers.UUIDField(required=False, allow_null=True)


def _skips_field():
    return SkipSerializer(many=True, required=False, max_length=30)


class StateSerializer(serializers.Serializer):
    skipped = _skips_field()
    # the exercise order the client set in the logger (Reorder), Probid 2 Dec
    order = serializers.ListField(child=serializers.UUIDField(), required=False, max_length=60)
    started_at = serializers.DateTimeField(required=False)
    paused_at = serializers.DateTimeField(required=False, allow_null=True)
    sets = StateSetSerializer(many=True)

    def validate_sets(self, v):
        if len(v) > 200:
            raise serializers.ValidationError("Send up to 200 sets.")
        return v


class EditWorkoutSerializer(serializers.Serializer):
    """"Edit workout" on a finished workout: start, end and every set that stays (H51-H53)."""

    started_at = serializers.DateTimeField()
    finished_at = serializers.DateTimeField()
    sets = StateSetSerializer(many=True)
    skipped = _skips_field()

    def validate_sets(self, v):
        if len(v) > 200:
            raise serializers.ValidationError("Send up to 200 sets.")
        return v


class PastWorkoutSerializer(EditWorkoutSerializer):
    """A missed workout logged the next day (H51a)."""

    date = serializers.DateField()
    program_day = serializers.IntegerField(required=False, allow_null=True)
    name = serializers.CharField(max_length=80, required=False, allow_blank=True)
    # the planned day whose workout this is, when logged on another day (Probid 26 Dec)
    for_date = serializers.DateField(required=False, allow_null=True)


class FeedbackSerializer(serializers.Serializer):
    effort = serializers.IntegerField(min_value=1, max_value=10)
    note = serializers.CharField(max_length=2000, required=False, allow_blank=True)


CHOICES = {
    "muscle": Muscle.choices, "equipment": Equipment.choices, "level": Level.choices, "log_type": LogType.choices,
}


def facet_counts(qs):
    """Filter panel: options with counts for Muscle / Equipment / Level / Source."""
    def counts(field):
        return dict(qs.order_by().values_list(field).annotate(n=Count("id")))

    m, e, lv = counts("muscle_group"), counts("equipment"), counts("level")
    src = dict(qs.order_by().values_list("is_builtin").annotate(n=Count("id")))
    return {
        "muscle": [{"value": k, "label": v, "count": m.get(k, 0)} for k, v in Muscle.choices],
        "equipment": [{"value": k, "label": v, "count": e.get(k, 0)} for k, v in Equipment.choices],
        "level": [{"value": k, "label": v, "count": lv.get(k, 0)} for k, v in Level.choices],
        "source": [{"value": "builtin", "label": "Built-in", "count": src.get(True, 0)},
                   {"value": "custom", "label": "Custom", "count": src.get(False, 0)}],
    }
