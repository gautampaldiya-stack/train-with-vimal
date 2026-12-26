from apps.common import units
import re

from rest_framework import serializers

from apps.common.validators import IMAGE_EXTENSIONS

from .models import (
    CHOICE_TYPES,
    Answer,
    Form,
    FormRequest,
    MEASURE_KEYS,
    MEASURES,
    Measurement,
    PhotoSet,
    ProgressPhoto,
    Question,
    QuestionType,
    Submission,
    WeightLog,
)

METRICS = {"", "weight", "height", "sleep_hours", "energy", "mood", "hunger", "soreness", "steps", *(k for k, _, _ in MEASURES)}


def _num(v, key, lo=-100000, hi=100000):
    if v in (None, ""):
        return None
    try:
        n = float(v)
    except (TypeError, ValueError):
        raise serializers.ValidationError({"settings": [f"{key}: enter a number."]}) from None
    if not lo <= n <= hi:
        raise serializers.ValidationError({"settings": [f"{key}: that number looks off."]})
    return n


ICON_RE = re.compile(r"^[a-zA-Z][a-zA-Z0-9_]{0,39}$")


def _settings(t, s, opts, metric=""):
    """Keeps only what the question's type uses, checked (Question.settings), plus the follow-up keys:
    `uid` (a question others follow, or a number another number is compared with) and `show_if`, one of
    {"uid", "is": "yes" | "no"} (a Yes / No answer; Probid 30 Nov, M76), {"uid", "below": n} (a rating under n,
    e.g. "Why is it below 80%?") and {"uid", "has": option} (that option picked; Probid 23 Dec, D-128)."""
    if not isinstance(s, dict):
        raise serializers.ValidationError({"settings": ["Send the settings as an object."]})
    out = _settings_type(t, s, opts, metric)
    uid = str(s.get("uid") or "").strip()[:40]
    if uid and t in (QuestionType.YES_NO, QuestionType.NUMBER, QuestionType.SCALE, QuestionType.SINGLE,
                     QuestionType.MULTIPLE):
        out["uid"] = uid
    cond = s.get("show_if")
    if isinstance(cond, dict) and str(cond.get("uid") or "").strip():
        c = {"uid": str(cond["uid"]).strip()[:40]}
        if cond.get("below") not in (None, ""):
            try:
                c["below"] = int(cond["below"])
            except (TypeError, ValueError):
                raise serializers.ValidationError({"settings": ["The cut-off is a whole number."]}) from None
            if not 1 <= c["below"] <= 10:
                raise serializers.ValidationError({"settings": ["The cut-off goes from 1 to 10."]})
        elif str(cond.get("has") or "").strip():
            c["has"] = " ".join(str(cond["has"]).split())[:120]
        else:
            c["is"] = "no" if cond.get("is") == "no" else "yes"
        out["show_if"] = c
    return out


def _option_meta(t, s, opts):
    """Each option's look (M76), in the options' order: subtitle, icon (a name from the app's icon set), the hint
    shown once it is picked, and for multiple choice `none` (picking it clears the others). Older forms sent only
    `subs` {option: subtitle}; it is read too."""
    raw = s.get("opts")
    subs = s.get("subs") if isinstance(s.get("subs"), dict) else {}
    if raw is not None and not isinstance(raw, list):
        raise serializers.ValidationError({"settings": ["Option details go as a list, one per option."]})
    raw = raw or []
    if raw and len(raw) != len(opts):
        raise serializers.ValidationError({"settings": ["Send one detail row per option."]})
    out = []
    for i, o in enumerate(opts):
        d = raw[i] if i < len(raw) and isinstance(raw[i], dict) else {}
        sub = " ".join(str((d.get("sub") if raw else subs.get(o)) or "").split())[:80]
        icon = str(d.get("icon") or "").strip()
        if icon and not ICON_RE.match(icon):
            raise serializers.ValidationError({"settings": [f"{o}: unknown icon."]})
        hint = " ".join(str(d.get("hint") or "").split())[:200]
        # the words shown for an option whose value stays (a profile option renamed, Probid 1 Dec)
        label = " ".join(str(d.get("label") or "").split())[:80]
        m = {}
        if label and label != o:
            m["label"] = label
        if sub:
            m["sub"] = sub
        if icon and t != QuestionType.DROPDOWN:
            m["icon"] = icon
        if hint and t != QuestionType.DROPDOWN:
            m["hint"] = hint
        if d.get("none") and t == QuestionType.MULTIPLE:
            m["none"] = True
        out.append(m)
    if sum(1 for m in out if m.get("none")) > 1:
        raise serializers.ValidationError({"settings": ["Only one option can be None."]})
    return out


# Units a number question can ask in, by its tag (Probid 30 Nov): weight kg / lb, body sizes cm / in.
def number_units(metric):
    if metric == "weight":
        return ("kg", "lb")
    if metric in ("height", *(set(MEASURE_KEYS) - {"body_fat", "muscle_mass"})):
        return ("cm", "in")
    return ()


def _settings_type(t, s, opts, metric):
    if t == QuestionType.NUMBER:
        out = {"input": "field" if s.get("input") == "field" else "stepper"}
        lo, hi = _num(s.get("min"), "Min"), _num(s.get("max"), "Max")
        if lo is not None and hi is not None and lo >= hi:
            raise serializers.ValidationError({"settings": ["Min must be less than Max."]})
        step = _num(s.get("step"), "Step", 0.01, 1000) or 0.1
        qstep = _num(s.get("quick_step"), "Quick pick step", 0.01, 1000) or step
        out.update({"min": lo, "max": hi, "step": step, "quick": bool(s.get("quick")), "quick_step": qstep})
        out["decimals"] = s.get("decimals") is not False  # off = whole numbers only
        digits = _num(s.get("digits"), "Max digits", 1, 15)
        if digits and out["input"] == "field":
            out["digits"] = int(digits)
        cmp = s.get("compare")
        if isinstance(cmp, dict) and str(cmp.get("uid") or "").strip():
            # e.g. Goal weight compared with Weight: the client sees "5 kg to lose"; the rule can make it a check
            rule = cmp.get("rule") if cmp.get("rule") in ("less", "more") else "any"
            out["compare"] = {"uid": str(cmp["uid"]).strip()[:40], "rule": rule}
        # kg / cm are the default and not stored; an untagged number (an onboarding field) may take either
        if s.get("unit") in (number_units(metric)[1:] if metric else ("lb", "in")):
            out["unit"] = s["unit"]
        return out
    if t in CHOICE_TYPES:
        meta = _option_meta(t, s, opts)
        out = {"opts": meta,
               # older app builds read the subtitles from here
               "subs": {o: m["sub"] for o, m in zip(opts, meta) if m.get("sub")}}
        if t == QuestionType.MULTIPLE:
            lo = _num(s.get("min_picks"), "Pick at least", 0, 30)
            hi = _num(s.get("max_picks"), "Pick up to", 1, 30)
            if lo is not None and hi is not None and lo > hi:
                raise serializers.ValidationError({"settings": ["Pick at least must not be more than Pick up to."]})
            if lo:
                out["min_picks"] = int(lo)
            if hi:
                out["max_picks"] = int(hi)
        return out
    if t == QuestionType.DATE:
        out = {}
        for k, label in (("min_age", "Youngest age"), ("max_age", "Oldest age")):
            n = _num(s.get(k), label, 0, 120)
            if n is not None:
                out[k] = int(n)
        if out.get("min_age") is not None and out.get("max_age") is not None and out["min_age"] > out["max_age"]:
            raise serializers.ValidationError({"settings": ["Youngest age must be less than Oldest age."]})
        if s.get("mode") == "range":  # the client picks a from and a to date (Probid 30 Nov)
            out["mode"] = "range"
        # age limits belong to a date of birth (one past date); older forms set them without the switch
        single_past = s.get("mode") != "range" and s.get("when") in (None, "past") and s.get("past") is not False
        if single_past and (s.get("dob") or (s.get("dob") is None and out)):
            out["dob"] = True
        else:
            out.pop("min_age", None)
            out.pop("max_age", None)
        if s.get("past") is False or s.get("when") == "future":
            out["when"] = "future"
        elif s.get("when") == "any":
            out["when"] = "any"
        return out
    if t == QuestionType.SCALE:  # own scales (Probid 30 Nov): 1–5, 1–10 or 0–10, with a word at each end
        lo = 0 if s.get("from") in (0, "0") else 1
        hi = int(s.get("to")) if str(s.get("to")) in ("5", "7", "10") else 5
        if metric:  # a progress tag reads 1–5
            lo, hi = 1, 5
        out = {"from": lo, "to": hi}
        for k in ("low", "high"):
            v = " ".join(str(s.get(k) or "").split())[:30]
            if v:
                out[k] = v
        return out
    if t == QuestionType.PHONE:
        cc = str(s.get("cc") or "+91").strip()
        if not re.match(r"^\+\d{1,4}$", cc):
            raise serializers.ValidationError({"settings": ["Country code looks off (e.g. +91)."]})
        return {"cc": cc}
    if t == QuestionType.MEASURES:
        units = s.get("units") or {}
        req = s.get("required") or []
        if not isinstance(units, dict) or not isinstance(req, list):
            raise serializers.ValidationError({"settings": ["Units go as {key: unit}, required as a list."]})
        lengths = set(MEASURE_KEYS) - {"body_fat", "muscle_mass"}
        return {"units": {k: "in" for k, u in units.items() if k in lengths and u == "in"},
                "required": [k for k in dict.fromkeys(req) if k in MEASURE_KEYS and (not opts or k in opts)]}
    return {}


class QuestionSerializer(serializers.ModelSerializer):
    id = serializers.IntegerField(required=False, allow_null=True)
    suggestions = serializers.ListField(child=serializers.CharField(max_length=120, allow_blank=True, trim_whitespace=False),
                                        required=False)

    class Meta:
        model = Question
        fields = ["id", "text", "type", "options", "scale_labels", "allow_other", "suggestions", "allow_skip", "settings", "help_text",
                  "required", "metric", "profile_key"]
        # Set by the built-in onboarding questionnaire (which profile field a question fills); the builder keeps it.
        read_only_fields = ["profile_key"]

    def validate(self, attrs):
        t = attrs.get("type")
        text = " ".join((attrs.get("text") or "").split())
        if not text:
            raise serializers.ValidationError({"text": ["Enter the question."]})
        attrs["text"] = text
        opts = [" ".join(o.split()) for o in attrs.get("options", []) if o and o.strip()]
        if t in CHOICE_TYPES:
            # "No" + Other ("Any known food allergies?") is two choices too
            if len(opts) + (1 if attrs.get("allow_other") else 0) < 2:
                raise serializers.ValidationError({"options": ["Add at least two options."]})
            if len({o.lower() for o in opts}) != len(opts):
                raise serializers.ValidationError({"options": ["Two options are the same."]})
            if len(opts) > 30:
                raise serializers.ValidationError({"options": ["Up to 30 options."]})
        elif t == QuestionType.PHOTO:  # options = the photos it asks for ("Front", "Side", "Back"; "Meal"…)
            if len({o.lower() for o in opts}) != len(opts):
                raise serializers.ValidationError({"options": ["Two photos have the same name."]})
            if len(opts) > 6 or any(len(o) > 20 for o in opts):
                raise serializers.ValidationError({"options": ["Up to 6 photos, each name up to 20 letters."]})
            attrs["allow_other"] = False
        elif t == QuestionType.MEASURES:  # options = the measure keys it asks; none = the client's tracked ones
            if any(o not in MEASURE_KEYS for o in opts):
                raise serializers.ValidationError({"options": ["Unknown measurement."]})
            opts = list(dict.fromkeys(opts))
            attrs["allow_other"] = False
            attrs["metric"] = ""
        else:
            opts = []
            # a scale can take "Other": the client writes their own answer (Probid 1 Dec)
            attrs["allow_other"] = bool(attrs.get("allow_other")) and t == QuestionType.SCALE
        attrs["options"] = opts
        tips = [" ".join(s.split()) for s in attrs.get("suggestions", []) if s and s.strip()]
        if t not in (QuestionType.SHORT, QuestionType.LONG):
            tips = []
        if len(tips) > 8:
            raise serializers.ValidationError({"suggestions": ["Up to 8 suggestions."]})
        attrs["suggestions"] = list(dict.fromkeys(tips))
        if t != QuestionType.PHOTO:
            attrs["allow_skip"] = True
        attrs["settings"] = _settings(t, attrs.get("settings") or {}, opts, attrs.get("metric") or "")
        if attrs["settings"].get("required"):
            attrs["required"] = True  # a measurement that must be filled makes the card required
        if t == QuestionType.SCALE:
            labels = attrs.get("scale_labels") or []
            st = attrs["settings"]
            points = st["to"] - st["from"] + 1
            if labels and len(labels) != points:
                if points != 5:  # a word per point only on 1–5; longer scales use the two end words
                    labels = []
                else:
                    raise serializers.ValidationError({"scale_labels": ["A scale has 5 labels."]})
            attrs["scale_labels"] = labels
        else:
            attrs["scale_labels"] = []
        if attrs.get("metric", "") not in METRICS:
            raise serializers.ValidationError({"metric": ["Unknown metric."]})
        return attrs


class FormRowSerializer(serializers.ModelSerializer):
    question_count = serializers.IntegerField(read_only=True, source="n_questions", default=0)
    sent_by = serializers.SerializerMethodField()
    built_in = serializers.SerializerMethodField()
    has_draft = serializers.SerializerMethodField()

    class Meta:
        model = Form
        fields = ["id", "name", "description", "type", "status", "is_parq", "question_count", "sent_by", "built_in", "has_draft",
                  "updated_at", "created_at"]
        read_only_fields = ["status", "is_parq"]

    def get_sent_by(self, obj):
        names = (self.context.get("senders") or {}).get(obj.id, [])
        return names

    def get_built_in(self, obj):
        """ "How it is sent" when no automation sends it: how the app asks it (D-50), else ""."""
        from .library import built_in

        live = self.context.get("live")
        return built_in(obj, live) if live is not None else ""

    def get_has_draft(self, obj):
        return obj.draft_questions is not None

    def validate_description(self, v):
        return " ".join((v or "").split())

    def validate_type(self, v):
        """A form with a photo or body measurements question can't become a daily check-in (Probid 22 Dec)."""
        f = self.instance
        if f is not None and v == "daily" and f.type != "daily":
            from .library import check_daily_types

            check_daily_types(v, [q for q in f.questions.all() if not q.is_removed])
            check_daily_types(v, f.draft_questions or [])
        return v

    def validate_name(self, v):
        v = " ".join(v.split())
        if len(v) < 2:
            raise serializers.ValidationError("Enter a form name.")
        return v


class FormDetailSerializer(FormRowSerializer):
    questions = serializers.SerializerMethodField()

    def get_questions(self, obj):
        """The builder's list: the unpublished draft when there is one (D-50), else the live questions."""
        if obj.draft_questions is not None:
            return obj.draft_questions
        return QuestionSerializer([q for q in obj.questions.all() if not q.is_removed], many=True).data

    class Meta(FormRowSerializer.Meta):
        fields = FormRowSerializer.Meta.fields + ["questions"]


class FormCreateSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=120)
    type = serializers.ChoiceField(choices=["onboarding", "weekly", "daily", "survey", "waiver"])
    start = serializers.ChoiceField(choices=["template", "blank"], default="template")


class QuestionsSerializer(serializers.Serializer):
    questions = QuestionSerializer(many=True)

    def validate_questions(self, v):
        # the built-in onboarding questionnaire alone has 57
        if len(v) > 80:
            raise serializers.ValidationError("Up to 80 questions.")
        return v


class AnswerSerializer(serializers.ModelSerializer):
    question_text = serializers.CharField(source="question.text", read_only=True)
    question_type = serializers.CharField(source="question.type", read_only=True)
    metric = serializers.CharField(source="question.metric", read_only=True)

    class Meta:
        model = Answer
        fields = ["id", "question", "question_text", "question_type", "metric", "value", "photo"]


def summary_line(sub):
    """'Weight 61.8 kg · energy 3/5 · knees sore'"""
    m = sub.metrics or {}
    parts = []
    if "weight" in m:
        parts.append(f"Weight {units.w(m['weight'])}")
    if "sleep_hours" in m:
        parts.append(f"{m['sleep_hours']} h sleep")
    if "energy" in m:
        parts.append(f"energy {m['energy']}/5")
    if "mood" in m:
        parts.append(f"mood {m['mood']}/5")
    note = m.get("note")
    if note:
        parts.append(str(note)[:40])
    return " · ".join(parts)


class SubmissionRowSerializer(serializers.ModelSerializer):
    client = serializers.SerializerMethodField()
    form_name = serializers.CharField(source="form.name", read_only=True)
    summary = serializers.SerializerMethodField()
    reviewed = serializers.SerializerMethodField()
    photo_count = serializers.SerializerMethodField()

    class Meta:
        model = Submission
        fields = ["id", "client", "form", "form_name", "form_type", "date", "week_number", "metrics", "summary",
                  "reviewed", "reviewed_at", "reply", "photo_count", "edited_at", "created_at"]

    def get_client(self, obj):
        u = obj.client
        return {"id": str(u.id), "full_name": u.full_name, "initials": u.initials, "avatar_color": u.avatar_color}

    def get_summary(self, obj):
        return summary_line(obj)

    def get_reviewed(self, obj):
        return obj.reviewed_at is not None

    def get_photo_count(self, obj):
        n = getattr(obj, "n_photos", None)
        return n if n is not None else obj.answers.exclude(photo="").exclude(photo__isnull=True).count()


class SubmissionDetailSerializer(SubmissionRowSerializer):
    answers = AnswerSerializer(many=True, read_only=True)
    reviewed_by_name = serializers.CharField(source="reviewed_by.full_name", read_only=True, default=None)
    photos = serializers.SerializerMethodField()

    body_comp = serializers.SerializerMethodField()

    class Meta(SubmissionRowSerializer.Meta):
        fields = SubmissionRowSerializer.Meta.fields + ["answers", "reviewed_by_name", "photos", "body_comp"]

    def get_body_comp(self, obj):
        """Weekly check-in: estimated body fat, fat mass and lean mass, and the change from the entry before."""
        if obj.form_type != "weekly":
            return None
        from .bodycomp import card

        return card(obj.client, obj.date)

    def get_photos(self, obj):
        """Photos sent with this check-in, one for each slot the question asks for (Front, Side, Back…)."""
        from .client_page import answer_photos

        return answer_photos(obj, self.context.get("request"))


class ReviewSerializer(serializers.Serializer):
    reply = serializers.CharField(max_length=2000, required=False, allow_blank=True)


class FormRequestSerializer(serializers.ModelSerializer):
    form_name = serializers.CharField(source="form.name", read_only=True)
    form_type = serializers.CharField(source="form.type", read_only=True)
    question_count = serializers.SerializerMethodField()
    status = serializers.SerializerMethodField()

    class Meta:
        model = FormRequest
        fields = ["id", "form", "form_name", "form_type", "question_count", "due_at", "filled_at", "status",
                  "created_at"]
        read_only_fields = ["filled_at"]

    def get_question_count(self, obj):
        return obj.form.questions.filter(is_removed=False).count()

    def get_status(self, obj):
        return "filled" if obj.filled_at else "waiting"


class WeightLogSerializer(serializers.ModelSerializer):
    class Meta:
        model = WeightLog
        fields = ["id", "date", "weight_kg", "source", "created_at"]
        read_only_fields = ["source"]


class MeasurementSerializer(serializers.ModelSerializer):
    """`values` = {key: number}; a key set to null is taken off that day. Keys are MEASURES' keys."""

    class Meta:
        model = Measurement
        fields = ["id", "date", "values", "created_at"]

    def validate_values(self, v):
        if not isinstance(v, dict):
            raise serializers.ValidationError("Send the measurements as {name: number}.")
        units = {k: u for k, _, u in MEASURES}
        out = {}
        for k, n in v.items():
            if k not in units:
                raise serializers.ValidationError({k: ["Not a measurement we track."]})
            if n is None or n == "":
                out[k] = None
                continue
            try:
                n = round(float(n), 1)
            except (TypeError, ValueError):
                raise serializers.ValidationError({k: ["Enter a number."]})
            lo, hi = (3, 70) if units[k] == "%" else (10, 300)
            if not lo <= n <= hi:
                raise serializers.ValidationError({k: ["Check this number."]})
            out[k] = n
        if not out:
            raise serializers.ValidationError("Enter at least one measurement.")
        return out


class ProgressPhotoSerializer(serializers.ModelSerializer):
    class Meta:
        model = ProgressPhoto
        fields = ["id", "pose", "image", "created_at"]

    def validate_image(self, f):
        ext = f.name.rsplit(".", 1)[-1].lower()
        if ext not in IMAGE_EXTENSIONS:
            raise serializers.ValidationError("Upload a JPG, PNG or WebP photo.")
        if f.size > 10 * 1024 * 1024:
            raise serializers.ValidationError("Photos can be up to 10 MB.")
        return f


class PhotoSetSerializer(serializers.ModelSerializer):
    photos = ProgressPhotoSerializer(many=True, read_only=True)

    class Meta:
        model = PhotoSet
        fields = ["id", "label", "date", "weight_kg", "submission", "photos", "created_at"]
        read_only_fields = ["submission"]
