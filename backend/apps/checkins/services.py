from datetime import timedelta
from decimal import Decimal, InvalidOperation

from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.activity.services import log as activity_log
from apps.notifications.services import notify, send_template

from .models import (
    CHOICE_TYPES,
    Answer,
    FormRequest,
    MEASURE_KEYS,
    FormType,
    Measurement,
    PhotoSet,
    ProgressPhoto,
    QuestionType,
    Submission,
    WeightLog,
)

SCALE_HOURS = {"5 h": 5, "6 h": 6, "7 h": 7, "8 h": 8, "9 h": 9}
DEFAULT_SLOTS = ["Front", "Side", "Back"]


def photo_slots(q):
    """The photos a photo question asks for, by name: its options ("Meal", "Label"…), else Front, Side, Back."""
    return list(q.options or DEFAULT_SLOTS)


def slot_key(label):
    return " ".join(str(label).split()).lower()


# A number question's unit (`settings.unit`) → kg / cm.
UNIT_FACTOR = {"lb": 0.45359237, "in": 2.54}


def is_yes(v):
    return v is True or str(v).strip().lower() in ("yes", "true", "1")


def is_no(v):
    return v is False or str(v).strip().lower() in ("no", "false", "0")


def follow_matches(cond, v):
    """True when answer `v` of the question a follow-up hangs on opens it (`settings.show_if`): Yes / No
    ({"is"}), a rating under the cut-off ({"below": n}; "Other: …" or no answer = closed) or an option picked
    ({"has": option}, single or multiple choice; D-128)."""
    if "below" in cond:
        if isinstance(v, bool) or v in (None, ""):
            return False
        try:
            return float(v) < float(cond["below"])
        except (TypeError, ValueError):
            return False
    if "has" in cond:
        picked = v if isinstance(v, list) else [v]
        return cond["has"] in [str(x).strip() for x in picked if x is not None]
    want = is_no if cond.get("is") == "no" else is_yes
    return want(v)


def visible_questions(questions, raw):
    """Ids of the questions the client is asked. A follow-up (`settings.show_if = {"uid": …, …}`) shows only
    while the question with that `settings.uid` has the answer it waits for (`follow_matches`: Yes / No, a rating
    under a cut-off, an option picked); a follow-up of a hidden one stays hidden.
    `raw(q)` gives the answer sent for q."""
    by_uid = {(q.settings or {}).get("uid"): q for q in questions if (q.settings or {}).get("uid")}
    memo = {}

    def shows(q, depth=0):
        if q.id in memo:
            return memo[q.id]
        cond = (q.settings or {}).get("show_if") or {}
        parent = by_uid.get(cond.get("uid")) if isinstance(cond, dict) else None
        ok = True
        if parent is not None and parent.id != q.id and depth < 10:
            ok = shows(parent, depth + 1) and follow_matches(cond, raw(parent))
        memo[q.id] = ok
        return ok

    return {q.id for q in questions if shows(q)}


def is_whole(q):
    """A Number question that takes whole numbers only: the builder's "Whole number", and Steps always."""
    return q.type == QuestionType.NUMBER and ((q.settings or {}).get("decimals") is False or q.metric == "steps")


def number_text(v):
    """An answer as text without a stray ".0" (8500.0 → "8500")."""
    return str(int(v)) if isinstance(v, float) and v.is_integer() else str(v)


def _clean_value(q, v):
    """Validate one answer against its question type. Returns the stored value (or None)."""
    if v in (None, "", []):
        return None
    t = q.type
    if t in (QuestionType.SHORT, QuestionType.LONG):
        v = str(v).strip()
        limit = 300 if t == QuestionType.SHORT else 3000
        if len(v) > limit:
            raise ValidationError({str(q.id): [f"Keep it under {limit} characters."]})
        return v
    if t == QuestionType.NUMBER:
        try:
            n = Decimal(str(v).replace(",", "."))
        except InvalidOperation:
            raise ValidationError({str(q.id): ["Enter a number."]})
        # the coach's unit for this question (lb / in): the answer stays as typed, its Progress number is kg / cm
        unit = (q.settings or {}).get("unit")
        m = n * Decimal(str(UNIT_FACTOR.get(unit, 1)))
        if q.metric == "weight" and not 20 <= m <= 400:
            raise ValidationError({str(q.id): [f"Enter your weight in {unit or 'kg'}."]})
        if q.metric == "height" and not 100 <= m <= 250:
            raise ValidationError({str(q.id): [f"Enter your height in {unit or 'cm'}."]})
        if q.metric == "steps" and (n != n.to_integral_value() or not 0 <= n <= 200000):
            raise ValidationError({str(q.id): ["Enter your steps as a whole number."]})
        if q.metric in MEASURE_KEYS and not ((3 <= m <= 70) if q.metric == "body_fat" else (10 <= m <= 300)):
            raise ValidationError({str(q.id): ["Check this number."]})
        lo, hi = (q.settings or {}).get("min"), (q.settings or {}).get("max")
        if (lo is not None and n < Decimal(str(lo))) or (hi is not None and n > Decimal(str(hi))):
            raise ValidationError({str(q.id): [f"Enter a number from {lo:g} to {hi:g}." if lo is not None and hi is not None
                                               else (f"Enter {lo:g} or more." if lo is not None else f"Enter {hi:g} or less.")]})
        st = q.settings or {}
        if is_whole(q) and n != n.to_integral_value():
            raise ValidationError({str(q.id): ["Enter a whole number."]})
        if st.get("digits") and len(str(abs(n)).replace(".", "").lstrip("0") or "0") > st["digits"]:
            raise ValidationError({str(q.id): [f"Up to {st['digits']} digits."]})
        # a whole-number question keeps a whole number: steps were stored as 8500.0 and showed so (Probid 23 Dec)
        return int(n) if is_whole(q) else float(n)
    if t == QuestionType.DATE:
        return _clean_date(q, v)
    if t == QuestionType.PHONE:
        return _clean_phone(q, v)
    if t == QuestionType.MEASURES:  # {key: number}, every row optional
        if not isinstance(v, dict):
            raise ValidationError({str(q.id): ["Send the measurements as {name: number}."]})
        st = q.settings or {}
        # inches the coach chose for a row are stored in cm, like every other measurement
        inch = dict(st.get("units") or {})
        if v.get("_unit") in ("in", "cm"):  # the client picked cm / in on the card (Probid 30 Nov): every row in it
            inch = {k: "in" for k in v} if v["_unit"] == "in" else {}
        v = {k: n for k, n in v.items() if k != "_unit"}
        v = {k: (round(float(n) * 2.54, 1) if inch.get(k) == "in" and n not in (None, "") else n) for k, n in v.items()}
        got = _measures(str(q.id), v, q.options)
        miss = [k for k in st.get("required") or [] if k not in got]
        if miss:
            raise ValidationError({str(q.id): [f"Add {', '.join(miss)}."]})
        return got or None
    if t == QuestionType.SCALE:
        st = q.settings or {}
        lo, hi = st.get("from", 1), st.get("to", 5)
        if q.allow_other and isinstance(v, str) and v.strip().lower().startswith("other:"):
            v = v.strip()
            if len(v) <= 6 or len(v) > 200:
                raise ValidationError({str(q.id): ["Write your answer."]})
            return v
        try:
            n = int(v)
        except (TypeError, ValueError):
            raise ValidationError({str(q.id): [f"Pick {lo} to {hi}."]})
        if not lo <= n <= hi:
            raise ValidationError({str(q.id): [f"Pick {lo} to {hi}."]})
        return n
    if t == QuestionType.YES_NO:
        if isinstance(v, bool):
            return v
        if str(v).lower() in ("yes", "true", "1"):
            return True
        if str(v).lower() in ("no", "false", "0"):
            return False
        raise ValidationError({str(q.id): ["Answer yes or no."]})
    if t in CHOICE_TYPES:
        values = v if isinstance(v, list) else [v]
        if t != QuestionType.MULTIPLE and len(values) > 1:
            raise ValidationError({str(q.id): ["Pick one."]})
        out = []
        for x in values:
            x = str(x).strip()
            if x in q.options:
                out.append(x)
            elif q.allow_other and x.lower().startswith("other:") and len(x) <= 200:
                out.append(x)
            else:
                raise ValidationError({str(q.id): ["Pick one of the options."]})
        if t == QuestionType.MULTIPLE:
            out = list(dict.fromkeys(out))
            st = q.settings or {}
            nones = {o for o, m in zip(q.options, st.get("opts") or []) if isinstance(m, dict) and m.get("none")}
            if len(out) > 1 and nones & set(out):
                raise ValidationError({str(q.id): [f"{next(iter(nones & set(out)))} goes alone."]})
            if st.get("min_picks") and len(out) < st["min_picks"] and not (nones & set(out)):
                raise ValidationError({str(q.id): [f"Pick at least {st['min_picks']}."]})
            if st.get("max_picks") and len(out) > st["max_picks"]:
                raise ValidationError({str(q.id): [f"Pick up to {st['max_picks']}."]})
            return out
        return out[0]
    return None


def _clean_date(q, v):
    """A date question (M76): ISO date, past or future as the coach set, and the age limits when it asks them.
    A range question (Probid 30 Nov) takes {"from", "to"} and keeps both, from not after to."""
    st = q.settings or {}
    if st.get("mode") == "range":
        if not isinstance(v, dict) or not v.get("from") or not v.get("to"):
            raise ValidationError({str(q.id): ["Pick both dates."]})
        a, b = _one_date(q, v["from"]), _one_date(q, v["to"])
        if a > b:
            raise ValidationError({str(q.id): ["The end date comes before the start."]})
        return {"from": a, "to": b}
    return _one_date(q, v)


def _one_date(q, v):
    from datetime import date as _date

    try:
        d = _date.fromisoformat(str(v)[:10])
    except ValueError:
        raise ValidationError({str(q.id): ["Pick a date."]}) from None
    st = q.settings or {}
    today = timezone.localdate()
    when = st.get("when") or "past"
    if when == "past" and d > today:
        raise ValidationError({str(q.id): ["Pick a date that has passed."]})
    if when == "future" and d < today:
        raise ValidationError({str(q.id): ["Pick today or a later date."]})
    age = today.year - d.year - ((today.month, today.day) < (d.month, d.day))
    if st.get("min_age") is not None and age < st["min_age"]:
        raise ValidationError({str(q.id): [f"You need to be at least {st['min_age']}."]})
    if st.get("max_age") is not None and age > st["max_age"]:
        raise ValidationError({str(q.id): ["Check the year."]})
    return d.isoformat()


# Digits after the code of a mobile number, by code (Probid 1 Dec: each country's own length); others 6-13.
# Same table as the app (core/data/country_codes.dart phoneDigits).
PHONE_DIGITS = {"+91": (10, 10), "+1": (10, 10), "+44": (10, 10), "+971": (9, 9), "+61": (9, 9), "+65": (8, 8), "+966": (9, 9), "+974": (8, 8), "+965": (8, 8), "+968": (8, 8), "+973": (8, 8), "+977": (10, 10), "+880": (10, 10), "+92": (10, 10), "+94": (9, 9), "+86": (11, 11), "+81": (10, 10), "+82": (9, 10), "+49": (10, 11), "+33": (9, 9), "+39": (9, 10), "+34": (9, 9), "+7": (10, 10), "+27": (9, 9), "+234": (10, 10), "+254": (9, 9), "+60": (9, 10), "+62": (9, 12), "+63": (10, 10), "+66": (9, 9), "+84": (9, 9), "+64": (8, 10), "+353": (9, 9), "+31": (9, 9), "+41": (9, 9), "+46": (7, 9), "+55": (10, 11), "+52": (10, 10), "+20": (10, 10), "+90": (10, 10), "+98": (10, 10)}


def _clean_phone(q, v):
    """A phone question (M76): "+<code> <number>"; India (+91) takes 10 digits starting 6-9, other countries their
    own length (PHONE_DIGITS), the rest 6-13."""
    import re

    raw = str(v).strip()
    cc = (q.settings or {}).get("cc") or "+91"
    m = re.match(r"^(\+\d{1,4})[\s-]*(.*)$", raw)
    if m:
        cc, raw = m.group(1), m.group(2)
    digits = re.sub(r"\D", "", raw)
    lo, hi = PHONE_DIGITS.get(cc, (6, 13))
    ok = bool(re.match(r"^[6-9]\d{9}$", digits)) if cc == "+91" else lo <= len(digits) <= hi
    if not ok:
        n = f"{lo}" if lo == hi else f"{lo}-{hi}"
        raise ValidationError({str(q.id): [f"Enter a {n}-digit mobile number." if cc in PHONE_DIGITS else "Enter a valid number."]})
    return f"{cc} {digits}"


def compare_errors(questions, cleaned):
    """Number questions compared with another (`settings.compare` {uid, rule}): with rule less / more the answer
    must be below / above the other one (e.g. a goal weight under the weight for fat loss)."""
    by_uid = {(q.settings or {}).get("uid"): q for q in questions if (q.settings or {}).get("uid")}
    errs = {}
    for q in questions:
        cmp = (q.settings or {}).get("compare") or {}
        other = by_uid.get(cmp.get("uid"))
        a, b = cleaned.get(q.id), cleaned.get(other.id) if other else None
        if other is None or a is None or b is None or cmp.get("rule") not in ("less", "more"):
            continue
        fa = float(a) * UNIT_FACTOR.get((q.settings or {}).get("unit"), 1)
        fb = float(b) * UNIT_FACTOR.get((other.settings or {}).get("unit"), 1)
        if cmp["rule"] == "less" and not fa < fb:
            errs[str(q.id)] = [f"Should be less than {other.text.lower()}."]
        if cmp["rule"] == "more" and not fa > fb:
            errs[str(q.id)] = [f"Should be more than {other.text.lower()}."]
    return errs


def _measures(key, v, allowed=None):
    """{key: number} of a measurements answer, checked: known keys (the question's own, when it names them), sane
    numbers (body fat 3–70 %, the rest 10–300 cm/kg)."""
    out = {}
    for k, n in v.items():
        if n in (None, ""):
            continue
        try:
            n = round(float(n), 1)
        except (TypeError, ValueError):
            raise ValidationError({key: [f"{k}: enter a number."]}) from None
        if k not in MEASURE_KEYS or (allowed and k not in allowed) or \
                not ((3 <= n <= 70) if k == "body_fat" else (10 <= n <= 300)):
            raise ValidationError({key: [f"{k}: that number looks off. Check it and try again."]})
        out[k] = n
    return out


def _metric_value(q, v):
    if v is None or not q.metric or (q.type == QuestionType.SCALE and not isinstance(v, (int, float))):
        return None  # a scale's "Other: …" answer has no number for Progress
    unit = (q.settings or {}).get("unit")
    if q.type == QuestionType.NUMBER and unit in UNIT_FACTOR:
        return round(float(v) * UNIT_FACTOR[unit], 1)
    if q.metric == "sleep_hours" and q.type == QuestionType.SCALE:
        labels = q.scale_labels or ["5 h", "6 h", "7 h", "8 h", "9 h"]
        return SCALE_HOURS.get(labels[v - 1], v + 4)
    if q.metric == "sleep_hours" and q.type in CHOICE_TYPES:  # "6.5 h" → 6.5
        try:
            return float(str(v).split()[0])
        except ValueError:
            return None
    return v


def _sunday(d, client=None):
    """The weekly check-in day on or after `d`: the client's schedule day (E29: photos, weight and measurements
    are due with the weekly check-in), Sunday without a client."""
    if client is None:
        return d + timedelta(days=6 - d.weekday())
    from .schedule import due_on_or_after

    return due_on_or_after(client, d)


def photo_week(client, day):
    """True when the weekly check-in of `day`'s week asks for photos: no set yet, or the last set before this week
    is at least the coach's N weeks old (ClientProfile.photo_every_weeks, default 2)."""
    monday = day - timedelta(days=day.weekday())
    last = (PhotoSet.objects.filter(client=client, photos__isnull=False, date__lt=monday)
            .order_by("-date").values_list("date", flat=True).first())
    if last is None:
        return True
    n = client.client_profile.photo_every_weeks or 1
    return _sunday(day, client) >= _sunday(last + timedelta(weeks=n), client)


def next_photos_due(client, today=None):
    """The day the next photo set is due (Progress "Next set due", Photos page): a weekly check-in day."""
    today = today or timezone.localdate()
    last = (PhotoSet.objects.filter(client=client, photos__isnull=False, date__lte=today)
            .order_by("-date").values_list("date", flat=True).first())
    n = client.client_profile.photo_every_weeks or 1
    return _sunday(max(last + timedelta(weeks=n), today) if last else today, client)


def measure_entry(client, day=None):
    """Measurements are one entry per period (the photo cadence, N weeks; Gautam 2026-10-16): the entry whose
    period still covers `day`, else None. Logging again in that period changes this entry, never adds one."""
    day = day or timezone.localdate()
    n = client.client_profile.photo_every_weeks or 1
    last = Measurement.objects.filter(client=client, date__lte=day).order_by("-date").first()
    if last and _monday(day) < _monday(last.date) + timedelta(weeks=n):
        return last
    return None


def next_measure_due(client, today=None):
    """The day the next measurements are due, with the weekly check-in: N weeks after the current entry's week,
    else this week's check-in day."""
    today = today or timezone.localdate()
    open_ = measure_entry(client, today)
    n = client.client_profile.photo_every_weeks or 1
    return _sunday(_monday(open_.date) + timedelta(weeks=n), client) if open_ else _sunday(today, client)


def _monday(d):
    return d - timedelta(days=d.weekday())


def plan_on(client, day):
    """The workout plan the client was on that day: the active one, or one that has ended since but ran then, so an
    old week keeps its number after a new plan starts (Probid 29 Dec: numbers start again at Week 1 per plan)."""
    from django.db.models import Q

    from apps.training.models import AssignmentStatus, ProgramAssignment

    return (ProgramAssignment.objects.filter(client=client, start_date__lte=day,
                                             status__in=[AssignmentStatus.ACTIVE, AssignmentStatus.ENDED])
            .filter(Q(status=AssignmentStatus.ACTIVE) | Q(end_date__gte=day))
            .select_related("program", "custom_program").order_by("-start_date", "-created_at").first())


def week_number(client, day):
    pa = plan_on(client, day)
    if pa:
        return (day - pa.start_date).days // 7 + 1
    start = client.client_profile.start_date or client.date_joined.date()
    return max(1, (day - start).days // 7 + 1)


@transaction.atomic
def submit(client, form, answers, files=None, *, request_obj=None, submission=None, note="", day=None):
    """Create (or, with `submission`, replace) a filled form. `answers` = {question_id: value},
    `files` = {question_id: [uploaded files]} for photo questions."""
    files = files or {}
    questions = list(form.questions.filter(is_removed=False))
    when = day or (submission.date if submission is not None else timezone.localdate())
    # Off weeks of "photos every N weeks" do not ask for photos, so the photo question is not required then.
    no_photos = form.type == "weekly" and not photo_week(client, when)
    cleaned, metrics = {}, {}
    # Older app builds send the auto "Body measurements" step as "-1": {key: number}, all optional.
    taken_in = answers.get("-1", answers.get(-1)) if isinstance(answers, dict) else None
    if taken_in:
        if not isinstance(taken_in, dict):
            raise ValidationError({"-1": ["Send the measurements as {name: number}."]})
        metrics.update(_measures("-1", taken_in))
    shown = visible_questions(questions, lambda q: answers.get(str(q.id), answers.get(q.id)))
    for q in questions:
        if q.id not in shown:  # a follow-up of a Yes / No answered No: not asked, not kept (Probid 30 Nov)
            cleaned[q.id] = None
            continue
        v = _clean_value(q, answers.get(str(q.id), answers.get(q.id)))
        has_photo = bool(files.get(str(q.id)))
        keep_photo = submission is not None and q.type == QuestionType.PHOTO and \
            submission.answers.filter(question=q).exclude(photo="").exists()
        skip = (no_photos or form.type == "daily") and q.type in (QuestionType.PHOTO, QuestionType.MEASURES)
        if q.required and v is None and not has_photo and not keep_photo and not skip:
            raise ValidationError({str(q.id): ["This question needs an answer."]})
        cleaned[q.id] = v
        if q.type == QuestionType.MEASURES and v:
            metrics.update(v)  # they go on Progress like the old step
        mv = _metric_value(q, v)
        if mv is not None:
            metrics[q.metric] = mv
    errs = compare_errors(questions, cleaned)
    if errs:
        raise ValidationError(errs)
    if note:
        metrics["note"] = note[:200]
    if isinstance(metrics.get("steps"), float):
        metrics["steps"] = int(metrics["steps"])
    today = day or timezone.localdate()
    is_new = submission is None
    if is_new:
        submission = Submission.objects.create(
            form=form, form_type=form.type, client=client, request=request_obj, date=today,
            week_number=week_number(client, today) if form.type == FormType.WEEKLY else None, metrics=metrics)
    else:
        submission.metrics = metrics
        submission.edited_at = timezone.now()
        submission.save(update_fields=["metrics", "edited_at", "updated_at"])
        submission.answers.exclude(question__type=QuestionType.PHOTO).delete()
    Answer.objects.bulk_create([Answer(submission=submission, question_id=qid, value=v)
                                for qid, v in cleaned.items() if v is not None])
    photo_set = None
    for q in questions:
        slots = photo_slots(q)
        keys = [slot_key(x) for x in slots]
        for n, f in enumerate(files.get(str(q.id), [])[:len(slots)]):
            if f.size > 10 * 1024 * 1024:
                raise ValidationError({str(q.id): ["Photos can be up to 10 MB."]})
            key = slot_key(getattr(f, "pose", None) or keys[n])
            if key not in keys:
                raise ValidationError({str(q.id): [f"This question asks for: {', '.join(slots)}."]})
            label = slots[keys.index(key)]
            submission.answers.filter(question=q, value=label).exclude(photo="").delete()  # a new photo for that slot
            Answer.objects.create(submission=submission, question=q, photo=f, value=label,
                                  private=not client.share_photos)
            if photo_set is None:
                label = f"Week {submission.week_number} check-in" if submission.week_number else form.name
                photo_set, _ = PhotoSet.objects.get_or_create(
                    client=client, submission=submission,
                    defaults={"label": label, "date": submission.date, "weight_kg": metrics.get("weight")})
            # Front, side and back also go on the Progress page, by pose.
            if key in ProgressPhoto.Pose.values:
                ProgressPhoto.objects.filter(photo_set=photo_set, pose=key).delete()
                ProgressPhoto.objects.create(photo_set=photo_set, pose=key, image=f, private=not client.share_photos)
    # Measurement answers (a question whose metric is waist, hips, …) also go on the Progress page.
    taken = {k: metrics[k] for k in MEASURE_KEYS if metrics.get(k) is not None}
    if taken:
        open_ = measure_entry(client, submission.date)
        save_measures(client, open_.date if open_ else submission.date, taken)
    if metrics.get("height") is not None:  # a question tagged Height fills the client profile (D-88)
        cp = client.client_profile
        cp.height_cm = Decimal(str(metrics["height"]))
        cp.save(update_fields=["height_cm"])
    if "weight" in metrics:
        # a weekly check-in sent early (Wed for Sun) logs the weight on the day it was weighed, never a future day
        WeightLog.objects.update_or_create(client=client, date=min(submission.date, timezone.localdate()),
                                           defaults={"weight_kg": Decimal(str(metrics["weight"])),
                                                     "source": "checkin"})
        cp = client.client_profile
        cp.current_weight_kg = Decimal(str(metrics["weight"]))
        cp.save(update_fields=["current_weight_kg"])
    if form.type == FormType.DAILY and metrics.get("steps") is not None:
        save_steps(client, submission.date, metrics["steps"])
    if request_obj and not request_obj.filled_at:
        request_obj.filled_at = timezone.now()
        request_obj.save(update_fields=["filled_at"])
    else:
        # The coach's open "Send now" copies of this form count as filled by it. The newest one is linked to this
        # check-in, so Client profile → Forms shows its answers (Probid 29 Dec: it showed "Filled" with none).
        open_reqs = list(FormRequest.objects.filter(client=client, form=form, filled_at__isnull=True)
                         .order_by("-created_at"))
        if open_reqs:
            FormRequest.objects.filter(id__in=[r.id for r in open_reqs]).update(filled_at=timezone.now())
            if submission.request_id is None:
                submission.request = open_reqs[0]
                submission.save(update_fields=["request", "updated_at"])
    if is_new:
        _after_submit(client, submission)
    return submission


def steps_habit(client):
    """The client's Steps habit (an active counter with the steps icon, or "steps" in its name), else None."""
    from django.db.models import Q

    from apps.habits.models import HabitAssignment

    a = (HabitAssignment.objects.filter(client=client, active=True, habit__deleted_at__isnull=True,
                                          habit__kind="counter")
         .filter(Q(habit__icon="steps") | Q(habit__name__icontains="steps")).select_related("habit")
         .order_by("-habit__icon").first())  # the steps icon first
    return a


def steps_on(client, day):
    """That day's steps from the Steps habit (what the client logged in Habits), else None."""
    from django.db.models import Q

    from apps.habits.models import HabitLog

    return (HabitLog.objects.filter(client=client, date=day).filter(Q(habit__icon="steps") | Q(habit__name__icontains="steps"))
            .order_by("-habit__icon").values_list("value", flat=True).first())


def save_steps(client, day, steps):
    """A daily check-in's Steps answer goes to the Steps habit too, so Habits, Today and the check-in show one
    number (Probid 23 Dec, D-128). No Steps habit = the answer stays only in the check-in."""
    from apps.habits.models import HabitLog

    a = steps_habit(client)
    if a is None:
        return
    h = a.eff
    log, _ = HabitLog.objects.get_or_create(habit=a.habit, client=client, date=day)
    log.value = int(steps)
    log.done = bool(h.target) and log.value >= h.target
    log.save()


def _after_submit(client, sub):
    from apps.automations.engine import fire_event, response_received

    activity_log(f"sent {sub.form.name}", "checkin", actor=client, target=sub, target_label=sub.form.name,
                 client=client)
    transaction.on_commit(lambda: response_received(client))
    transaction.on_commit(lambda: fire_event("form_sent", client, dedupe=f"sub:{sub.id}",
                                             context={"form": str(sub.form_id)}))
    target = client.client_profile.target_weight_kg
    w = sub.metrics.get("weight")
    if target and w is not None:
        cp = client.client_profile
        start = cp.start_weight_kg or Decimal(str(w))
        losing = start >= target
        reached = Decimal(str(w)) <= target if losing else Decimal(str(w)) >= target
        if reached:
            transaction.on_commit(lambda: fire_event("goal_weight", client, dedupe="goal_weight"))
            from datetime import date as _date

            from apps.notifications.reminders import once
            from apps.notifications.staff import coach_notice

            # Once per goal (a new target can ring again): the day is a fixed marker, the ref carries the target.
            if once(client, "goal_weight", f"{target}", _date(2000, 1, 1)):
                coach_notice(client, "client_goal_reached", f"{client.full_name} reached their goal weight",
                             f"{float(w):g} kg (goal {float(target):g} kg)", push=True)
    trainer = client.client_profile.trainer
    if trainer and sub.form_type in (FormType.WEEKLY, FormType.DAILY, FormType.SURVEY):
        if sub.form_type == FormType.DAILY:
            # Daily pulses are many: only the trainer's bell (and the toast while the app is open), no push or
            # email, and never the admin. Off with Me → Notifications → New check-in, like the weekly one.
            from apps.notifications.models import Channel, StaffNotificationPreference
            from apps.notifications.services import notify

            from .serializers import summary_line

            from apps.common import units

            p = StaffNotificationPreference.objects.filter(user=trainer).first()
            if p is None or p.new_checkin:
                with units.viewing(trainer):  # the coach reads kg / cm, not the client's lb (PC test 23 Dec)
                    line = summary_line(sub)
                notify(trainer, "checkin_submitted", f"{client.full_name} sent their daily check-in",
                       line, actor=client, channels=[Channel.IN_APP],
                       data={"route": f"/checkins/{sub.id}", "submission": str(sub.id)})
        else:
            from apps.notifications.staff import team_alert

            label = f"week {sub.week_number} check-in" if sub.week_number else sub.form.name
            team_alert("checkin_submitted", client, f"{client.full_name} sent their {label}",
                       notify_event="checkin_submitted", actor=client, trainer=trainer, pref="new_checkin",
                       data={"route": f"/checkins/{sub.id}", "submission": str(sub.id)})


@transaction.atomic
def review(sub, *, actor, reply=""):
    sub.reviewed_at = timezone.now()
    sub.reviewed_by = actor
    sub.reply = reply or ""
    sub.save(update_fields=["reviewed_at", "reviewed_by", "reply", "updated_at"])
    activity_log("reviewed a check-in", "checkin", actor=actor, target=sub.client, target_label=sub.form.name,
                 client=sub.client)
    if reply:
        from apps.notifications.models import ReminderPreference

        pref = ReminderPreference.objects.filter(user=sub.client).first()
        if pref is None or pref.trainer_reply:
            send_template(sub.client, "coach-feedback", actor=actor,
                          data={"route": f"/checkins/{sub.id}", "submission": str(sub.id), "reply": reply[:300]})
    return sub


def unreview(sub):
    sub.reviewed_at = None
    sub.reviewed_by = None
    sub.save(update_fields=["reviewed_at", "reviewed_by", "updated_at"])
    return sub


def form_route(req):
    """Where a form notification opens in the client app: its own card's page, or the form to fill."""
    t = req.form.type
    return "/checkins/weekly" if t == "weekly" else "/checkins/daily" if t == "daily" else f"/checkins/forms/{req.id}"


def is_setup_form(form):
    """The new client questionnaire (onboarding, not the PAR-Q) is the app's setup steps, not a form of its own."""
    return form.type == "onboarding" and not form.is_parq


def send_form(client, form, *, actor=None, automation_run=None, due_at=None, channels=None):
    """Client profile → Send a form (or an automation step).

    The onboarding questionnaire makes no second copy: the client is sent to the setup steps, which fill her profile
    and start photos (the one "Onboarding questionnaire" in her forms list). Returns None then."""
    if is_setup_form(form):
        notify(client, "form_request", "Finish your setup",
               "Your coach is waiting for your answers. It takes a few minutes.",
               actor=actor, channels=channels, data={"route": "/setup"})
        activity_log(f"sent {form.name}", "checkin", actor=actor, target=client, target_label=form.name,
                     client=client)
        return None
    req = FormRequest.objects.create(form=form, client=client, sent_by=actor, automation_run=automation_run,
                                     due_at=due_at)
    notify(client, "form_request", f"{form.name}", "Your coach sent you a form. It takes a few minutes.",
           actor=actor, channels=channels, data={"route": form_route(req), "request": str(req.id)})
    activity_log(f"sent {form.name}", "checkin", actor=actor, target=client, target_label=form.name, client=client)
    return req


def streak(client, form_type="daily"):
    """'6-day streak' — consecutive days up to today with a submission of this type."""
    days = set(Submission.objects.filter(client=client, form_type=form_type)
               .order_by("-date").values_list("date", flat=True)[:400])
    d = timezone.localdate()
    if d not in days:
        d = d - timezone.timedelta(days=1)
    n = 0
    while d in days:
        n += 1
        d -= timezone.timedelta(days=1)
    return n


def save_photo(client, *, pose, image, label=None, day=None):
    day = day or timezone.localdate()
    ps, _ = PhotoSet.objects.get_or_create(client=client, date=day, submission=None,
                                           defaults={"label": label or "Progress photos"})
    if ps.weight_kg is None:
        w = WeightLog.objects.filter(client=client, date__lte=day).order_by("-date").first()
        if w:
            ps.weight_kg = w.weight_kg
            ps.save(update_fields=["weight_kg"])
    ProgressPhoto.objects.filter(photo_set=ps, pose=pose).delete()
    return ProgressPhoto.objects.create(photo_set=ps, pose=pose, image=image, private=not client.share_photos)


def save_measures(client, day, values):
    """Merge {key: number | None} into the day's measurements. None takes a key off; an empty day is deleted."""
    m = Measurement.objects.filter(client=client, date=day).first()
    v = dict(m.values) if m else {}
    for k, n in values.items():
        if n is None:
            v.pop(k, None)
        else:
            v[k] = float(n)
    # body fat is worked out from waist / neck (/ hips) and height, never typed in (Probid 30 Nov)
    from .bodycomp import for_values

    bf = for_values(client, v)
    if bf is not None:
        v["body_fat"] = bf
    else:
        v.pop("body_fat", None)
    if not v:
        if m:
            m.delete()
        return None
    if m:
        m.values = v
        m.save(update_fields=["values"])
        return m
    return Measurement.objects.create(client=client, date=day, values=v)


def _log_plain_body(client, day, what, after):
    """Coach's feed (client profile → Activity, kind Body): "Riya logged body weight · 72.3 kg → 71.6 kg"
    (from the weigh-in before), or "Riya added measurements · Waist 84 cm, Hips 101 cm"."""
    from .models import MEASURES

    if "weight" in after:
        prev = (WeightLog.objects.filter(client=client, date__lt=day).order_by("-date")
                .values_list("weight_kg", flat=True).first())
        now = f"{float(after['weight']):g} kg"
        activity_log("logged body weight", "body", actor=client, client=client, target_label=now,
                     change=(f"{float(prev):g} kg", now) if prev is not None else None)
        return
    names = {k: (lbl, u) for k, lbl, u in MEASURES}
    parts = [f"{names[k][0]} {float(v):g} {names[k][1]}" for k, v in after.items() if k in names and v is not None]
    if parts:
        activity_log("added measurements", "body", actor=client, client=client,
                     meta={"note": ", ".join(parts[:3]) + (f" +{len(parts) - 3}" if len(parts) > 3 else "")})


def log_body_change(client, day, what, before, after):
    """A weigh-in or measurement for a past day, or a change to one already logged, goes in My activity
    (and the coach's feed) as its own line, so an edit never hides. before / after = {key: number}."""
    from apps.common.utils import dfmt

    from .models import MEASURES

    today = timezone.localdate()
    names = {k: (lbl, u) for k, lbl, u in MEASURES} | {"weight": ("Weight", "kg")}
    changed = [k for k in after if k in before and before[k] != after[k]]
    gone = [k for k in before if k not in after]
    if not changed and not gone and day >= today:
        _log_plain_body(client, day, what, after)
        return  # a plain log for today: it already shows as "Logged …" in My activity
    on = dfmt(day, "%a, %-d %b")
    edit = bool(changed or gone)
    title = f"You {'changed' if edit else 'added'} {what} for {on}"

    def n(v):
        return f"{float(v):g}"

    rows = []
    for k in sorted(set(before) | set(after), key=lambda k: list(names).index(k) if k in names else 99):
        lbl, u = names.get(k, (k, ""))
        if k in changed:
            rows.append([lbl, f"{n(before[k])} → {n(after[k])} {u}".strip()])
        elif k in gone:
            rows.append([lbl, f"{n(before[k])} {u} → removed".strip()])
        elif k not in before:
            rows.append([lbl, f"{n(after[k])} {u}".strip()])
    if not rows:
        return
    rows.append(["For", on + (" (a past day)" if day < today else "")])
    sub = ", ".join(r[0] for r in rows[:-1][:3]) + (f" +{len(rows) - 4}" if len(rows) > 4 else "")
    activity_log(title[4:].replace("your", "their"), "body", actor=client, client=client,
                 meta={"note": sub, "mine": {"t": title, "s": sub, "rows": rows, "k": "Check-ins", "icon": "scale",
                                "color": "amber", "link": "/progress", "label": "See progress"}})
