"""Client profile (staff) → Logs → Daily / Weekly check-ins tables, and the Progress tab's extra numbers.

Every day (or Sunday) of the range is a row, so a check-in that never came shows as "Not sent" / "Missed".
"""
from datetime import timedelta

from django.utils import timezone

from .defaults import SCALE_ENERGY, SCALE_HUNGER
from .client_page import answer_photos
from .models import DEFAULT_MEASURES, MEASURES, PhotoSet, QuestionType, Submission


def _label(v, labels):
    try:
        i = int(round(float(v)))
    except (TypeError, ValueError):
        return None
    return labels[i - 1] if 1 <= i <= len(labels) else None


def _long_answer(sub):
    for a in sub.answers.all():
        if a.question.type == "long" and isinstance(a.value, str) and a.value.strip():
            return a.value.strip()
    return (sub.metrics or {}).get("note") or ""


def answer_text(a):
    """One answer as the coach reads it in Logs: "Yes", "4 / 5", "Water, Meditation", "9000"."""
    from .client_forms import _answer

    return _answer(a)


def _norm(t):
    return " ".join(str(t or "").lower().replace("?", " ").split())


def daily_columns():
    """The Daily check-ins table's columns: the questions of the daily form clients fill now (library.live_form),
    in its order. Follow-ups (show_if), photos and body measurements are left out; the drawer shows every answer.
    Before 23 Dec the table always showed the first default form's Sleep / Energy / Mood / Hunger / Steps, so a
    coach who replaced that form saw the old fields with blanks (Probid 23 Dec)."""
    from .library import live_form

    form = live_form("daily")
    if form is None:
        return []
    qs = sorted((q for q in form.questions.all() if not q.is_removed
                 and q.type not in (QuestionType.PHOTO, QuestionType.MEASURES)
                 and not (q.settings or {}).get("show_if")), key=lambda q: (q.order, q.id))
    return [{"key": str(q.id), "label": q.text, "type": q.type, "metric": q.metric or "", "norm": _norm(q.text)}
            for q in qs]


def _cells(sub, cols):
    """{column key: answer text} for one submission. An answer of an older daily form fills the column with the
    same question, the same words, or the same progress tag (weight, sleep, steps…)."""
    answers = [a for a in sub.answers.all() if not a.photo and a.value not in (None, "", [])]
    by_id = {a.question_id: a for a in answers}
    by_text = {_norm(a.question.text): a for a in answers}
    by_metric = {a.question.metric: a for a in answers if a.question.metric}
    out = {}
    for c in cols:
        a = by_id.get(int(c["key"])) or by_text.get(c["norm"]) or (by_metric.get(c["metric"]) if c["metric"] else None)
        if a is not None:
            out[c["key"]] = answer_text(a)
    return out


def _all_answers(sub):
    """Every answer of the check-in, follow-ups included, in the form's order (the drawer's list)."""
    return [{"q": a.question.text, "a": answer_text(a)}
            for a in sorted(sub.answers.all(), key=lambda a: (a.question.order, a.question_id))
            if not a.photo and a.value not in (None, "", []) and a.question.type != QuestionType.MEASURES]


def daily_rows(client, start, end, params, request=None):
    from apps.clients.logs import days_desc, page_of
    from apps.habits.models import HabitLog
    from apps.nutrition.models import WaterLog

    today = timezone.localdate()
    subs = {}
    for s in (Submission.objects.filter(client=client, form_type="daily", date__range=(start, end))
              .prefetch_related("answers__question").order_by("created_at")):
        subs[s.date] = s  # the last one sent that day
    steps = dict(HabitLog.objects.filter(client=client, date__range=(start, end), habit__name__icontains="steps",
                                         value__gt=0).values_list("date", "value"))
    water = dict(WaterLog.objects.filter(client=client, date__range=(start, end), ml__gt=0).values_list("date", "ml"))
    cols = daily_columns()
    rows = []
    for d in days_desc(start, end, client):
        s = subs.get(d)
        if s is None and d == today:
            continue  # today's may still come
        m = (s.metrics or {}) if s else {}
        sleep = m.get("sleep_hours")
        rows.append({
            "id": str(s.id) if s else None, "date": d, "sent_at": s.created_at if s else None,
            "sleep": float(sleep) if isinstance(sleep, (int, float)) else None,
            "energy": _label(m.get("energy"), SCALE_ENERGY), "mood": _label(m.get("mood"), SCALE_ENERGY),
            "hunger": _label(m.get("hunger"), SCALE_HUNGER), "soreness": m.get("soreness"),
            "steps": steps.get(d), "water": round(water[d] / 1000, 1) if d in water else None,
            "weight": float(m["weight"]) if isinstance(m.get("weight"), (int, float)) else None,
            "note": _long_answer(s) if s else "",
            "reviewed": bool(s and s.reviewed_at), "reply": s.reply if s else "",
            "cells": _cells(s, cols) if s else {}, "answers": _all_answers(s) if s else [],
        })
    week = [today - timedelta(days=i) for i in range(7)]
    sent = Submission.objects.filter(client=client, form_type="daily", date__in=week).values("date").distinct().count()
    out = page_of(rows, params)
    out["week"] = {"sent": sent, "days": 7}
    out["columns"] = [{"key": c["key"], "label": c["label"], "type": c["type"]} for c in cols]
    return out


def weekly_rows(client, start, end, params, request=None):
    """One row per weekly due date of the range, newest first: the check-in sent for it, or Missed once its window
    closed. Keyed by the client's own due day (schedule), like the client's Check-ins page. A check-in is stored on
    its due date, so one sent early for this week's coming due day (e.g. on Wednesday for Sunday) has a date after
    today; the table used to stop at today and Sunday, so it never showed (Probid 23 Dec)."""
    from apps.clients.logs import client_start, page_of

    from . import schedule
    from .services import week_number

    today = timezone.localdate()
    begin = max(start, client_start(client))
    wd, _t = schedule.slot(client)
    last = schedule.due_for(client, min(end, today), wd)  # the due date open now (or the next one)
    subs = list(Submission.objects.filter(client=client, form_type="weekly",
                                          date__range=(begin - timedelta(days=schedule.after_days()), last))
                .select_related("reviewed_by").prefetch_related("answers__question").order_by("-created_at"))
    sets = {p.submission_id: p for p in PhotoSet.objects.filter(client=client, submission__in=subs)
            .prefetch_related("photos")}
    by_due = {}
    for s in subs:
        by_due.setdefault(schedule.due_for(client, s.date, wd), s)  # the newest one sent for that due date
    rows = []
    d = last
    first = schedule.due_on_or_after(client, begin, wd)
    while d >= first:
        s = by_due.get(d)
        if s is not None:
            m = s.metrics or {}
            photos = answer_photos(s, request)
            if not photos:  # photos sent from the Progress page with this check-in
                ps = sets.get(s.id)
                photos = [{"label": p.get_pose_display(), "pose": p.pose,
                           "image": request.build_absolute_uri(p.image.url) if request else p.image.url}
                          for p in (ps.photos.all() if ps else []) if not p.private]
            rows.append({
                "id": str(s.id), "week": s.week_number or week_number(client, s.date), "date": s.date,
                "sent_at": s.created_at, "status": "reviewed" if s.reviewed_at else "to_review",
                "weight": float(m["weight"]) if isinstance(m.get("weight"), (int, float)) else None,
                "photo_count": len(photos), "photos": photos, "note": _long_answer(s), "reply": s.reply,
                "reviewer": s.reviewed_by.full_name if s.reviewed_by else None,
            })
        elif d + timedelta(days=schedule.after_days()) < today and d >= client_start(client) + timedelta(days=6):
            rows.append({"id": None, "week": week_number(client, d), "date": d, "status": "missed"})
        d -= timedelta(days=7)
    mark_new_plans(client, rows)
    out = page_of(rows, params)
    # The card's line: the client's own day and the days it can be filled (Settings → Weekly check-in).
    _wd, opens, days = schedule.rules()
    out["sub"] = f"Every {schedule.DAY_NAMES[wd]} · filled {schedule.window_text(wd, days, opens)}"
    return out


def mark_new_plans(client, rows, key="date"):
    """Week numbers start again at Week 1 with each new plan (Probid 29 Dec), so the first week of a plan that has an
    older week under it gets `new_plan` {name, start}: the list draws a "New plan from …" line there."""
    from .services import plan_on

    plans = [plan_on(client, r[key]) for r in rows]
    for i, (r, pa) in enumerate(zip(rows, plans)):
        older = plans[i + 1:i + 2]
        if pa is not None and older and (older[0] is None or older[0].id != pa.id):
            r["new_plan"] = {"name": pa.effective_program.name, "start": pa.start_date}


def personal_bests(client, limit=8):
    """Personal bests table: per exercise the heaviest set of the first day logged (Start) and the heaviest
    set ever (Best), most-logged exercises first."""
    from django.db.models import Count

    from apps.training.models import SetLog

    base = SetLog.objects.filter(workout__client=client, workout__status="completed", done=True, is_warmup=False,
                                 weight_kg__isnull=False, weight_kg__gt=0)
    out = []
    for row in base.values("exercise_id", "exercise__name").annotate(n=Count("id")).order_by("-n")[:limit]:
        sets = list(base.filter(exercise_id=row["exercise_id"]).order_by("workout__date", "-weight_kg", "-reps")
                    .values("workout__date", "weight_kg", "reps"))
        first = sets[0]
        best = max(sets, key=lambda s: (s["weight_kg"], s["reps"] or 0))
        out.append({"exercise": row["exercise_id"], "name": row["exercise__name"],
                    "start": {"kg": float(first["weight_kg"]), "reps": first["reps"], "date": first["workout__date"]},
                    "best": {"kg": float(best["weight_kg"]), "reps": best["reps"], "date": best["workout__date"]}})
    return out


def progress_extras(client):
    cp = client.client_profile
    tracked = set(cp.measure_keys or DEFAULT_MEASURES)
    return {
        "goal": float(cp.target_weight_kg) if cp.target_weight_kg is not None else None,
        "start": {"kg": float(cp.start_weight_kg) if cp.start_weight_kg is not None else None,
                  "date": cp.start_date or client.date_joined.date()},
        "measures": [{"key": k, "label": lbl, "unit": u, "tracked": k in tracked} for k, lbl, u in MEASURES
                     if k != "body_fat"],  # body fat is calculated, so it is not a measure to ask
        "measure_every_weeks": cp.photo_every_weeks,
        "lifts": personal_bests(client),
    }
