"""Activity feed → tap a row (M77, Probid 30 Nov): what the detail sheet shows, built here so every app shows the same.

Shape: {id, kind, title, who, when, source, change: {from, to} | None, client: {id, name} | None, tab, log,
stats: [{label, value}], sections: [{title, sub, rows: [{label, value, sub}]}], note}. [tab] / [log] = where
"View client" opens the client profile (Logs → Workouts / Meals / Daily / Weekly, Plans, else Overview).
"""
from apps.common import units
from decimal import Decimal

from django.utils import timezone

from apps.common.utils import dfmt


def _num(v):
    if v is None:
        return ""
    v = float(v)
    return f"{v:g}"


def _mins(sec):
    sec = int(sec or 0)
    return f"{sec // 3600} h {sec % 3600 // 60} min" if sec >= 3600 else f"{max(1, round(sec / 60))} min" if sec else ""


def _set_line(s):
    """"60 kg × 8", "BW × 12", "45 s", "12:00 · 132 bpm"."""
    parts = []
    if s.seconds:
        m, sec = divmod(int(s.seconds), 60)
        parts.append(f"{m}:{sec:02d}" if m else f"{sec} s")
    if s.weight_kg is not None or s.reps:
        w = "BW" if s.is_bodyweight and not s.weight_kg else (units.w(s.weight_kg, 2) if s.weight_kg is not None else "")
        parts.append(f"{w} × {s.reps}" if w and s.reps else (w or f"{s.reps} reps"))
    if s.bpm:
        parts.append(f"{s.bpm} bpm")
    return " · ".join(parts) or "Done"


def _workout(wl):
    from apps.training.models import ProgramExercise

    sets = list(wl.sets.filter(done=True).select_related("exercise", "program_exercise").order_by("id"))
    groups, order = {}, []
    for s in sets:
        key = s.program_exercise_id or f"e{s.exercise_id}"
        if key not in groups:
            groups[key] = []
            order.append(key)
        groups[key].append(s)
    sections = []
    volume = Decimal(0)
    for key in order:
        rows = groups[key]
        ex, pe = rows[0].exercise, rows[0].program_exercise
        sub = ""
        if isinstance(pe, ProgramExercise) and (pe.bpm_min or pe.bpm_max):
            got = [r.bpm for r in rows if r.bpm]
            target = f"{pe.bpm_min or ''}–{pe.bpm_max or ''}".strip("–")
            sub = f"Target {target} bpm" + (f" · got {round(sum(got) / len(got))} bpm" if got else "")
        out = []
        for i, r in enumerate(rows, 1):
            if r.weight_kg and r.reps and not r.is_warmup:
                volume += r.weight_kg * r.reps
            label = "W" if r.is_warmup else ("D" if r.set_type == "drop" else str(i))
            out.append({"label": f"Set {label}", "value": _set_line(r), "sub": "Personal best" if r.is_pr else ""})
        sections.append({"title": ex.name, "sub": sub, "rows": out})
    stats = [{"label": "Date", "value": wl.date.strftime("%a, %d %b")}]
    if wl.duration_seconds:
        stats.append({"label": "Time", "value": _mins(wl.duration_seconds)})
    stats.append({"label": "Sets", "value": f"{wl.sets_done} of {wl.sets_planned}" if wl.sets_planned else str(len(sets))})
    if volume:
        stats.append({"label": "Volume", "value": units.w_volume(volume)})
    if wl.effort:
        stats.append({"label": "Effort", "value": f"{wl.effort}/10"})
    return stats, sections, wl.note or ""


def _meal(client, day, meal_name):
    from apps.nutrition.models import FoodLogEntry

    rows = list(FoodLogEntry.objects.filter(client=client, date=day, meal_name=meal_name).order_by("logged_at"))
    if not rows:
        return [{"label": "Date", "value": day.strftime("%a, %d %b")}], [], "Nothing logged for this meal any more."
    kcal = sum((r.kcal for r in rows), Decimal(0))
    p = sum((r.protein for r in rows), Decimal(0))
    c = sum((r.carbs for r in rows), Decimal(0))
    f = sum((r.fat for r in rows), Decimal(0))
    at = timezone.localtime(rows[0].logged_at)
    stats = [
        {"label": "Date", "value": day.strftime("%a, %d %b")},
        {"label": "Time", "value": at.strftime("%I:%M %p").lstrip("0").lower()},
        {"label": "Calories", "value": f"{round(kcal)} kcal"},
        {"label": "P / C / F", "value": f"{round(p)} / {round(c)} / {round(f)} g"},
    ]
    foods = [{"label": r.name, "value": f"{_num(r.quantity)} {r.unit_name}".strip(),
              "sub": " · ".join(x for x in [f"{round(r.kcal)} kcal",
                                            "off plan" if r.source == FoodLogEntry.Source.OFF_PLAN else "",
                                            f"swapped from {r.swapped_from}" if r.swapped_from else ""] if x)}
             for r in rows]
    return stats, [{"title": "Foods", "sub": "", "rows": foods}], ""


def _answer(v):
    if v is None or v == "" or v == []:
        return "—"
    if isinstance(v, bool):
        return "Yes" if v else "No"
    if isinstance(v, list):
        return ", ".join(str(x) for x in v)
    if isinstance(v, float):
        return _num(v)
    return str(v)


def _checkin(sub):
    answers = sub.answers.select_related("question").order_by("question__order")
    rows = [{"label": a.question.text, "value": "Photo" if a.photo else _answer(a.value), "sub": ""} for a in answers]
    stats = [{"label": "Date", "value": sub.date.strftime("%a, %d %b")},
             {"label": "Sent", "value": timezone.localtime(sub.created_at).strftime("%I:%M %p").lstrip("0").lower()}]
    if sub.week_number:
        stats.append({"label": "Week", "value": str(sub.week_number)})
    if sub.form_type == "weekly":
        stats.append({"label": "Review", "value": "Reviewed" if sub.reviewed_at else "To review"})
    return stats, [{"title": sub.form.name, "sub": "", "rows": rows}], sub.reply or ""


def _app(source):
    """"Admin · Web" → "on the web", "Client · Android app" → "in the Android app"."""
    where = (source or "").rpartition("·")[2].strip()
    if not where or where == "System":
        return ""
    return "on the web" if where == "Web" else f"in the {where}"


def summary(e):
    """One plain sentence (Probid 13 Dec: no "When / By / From" tiles): "Vimal Singh applied new branding on
    Sat, 13 Dec at 10:35 am, on the web."."""
    when = timezone.localtime(e.created_at)
    who = e.actor_label or ("An automation" if e.actor_type == "automation" else "The system")
    what = f"{who} {e.verb}".strip()
    t = e.target_label
    if e.target_type == "Automation" and t:
        what += f" “{t}”"  # "turned on an automation “de”" (Probid 15 Dec: "de" alone read as cut text)
    elif t and t.lower() not in what.lower() and not (e.client_id and t == e.client.full_name and e.client.full_name in what):
        what += f" ({t})"
    day = dfmt(when, "%a, %-d %b")
    clock = dfmt(when, "%-I:%M %p").lower()
    app = _app(e.source)
    return f"{what} on {day} at {clock}{', ' + app if app else ''}."


def row_line(e):
    """The second line of an Activity row, in words: "Brand colour: Blue → Green", "Weight: kg → lb",
    "Push day · 18 of 18 sets · 52 min · 3,240 kg", else the note or the item."""
    meta = e.meta or {}
    if e.change_from or e.change_to:
        return f"{e.change_from or '—'} → {e.change_to or '—'}"
    changes = [str(c) for c in (meta.get("changes") or [])]
    if changes:
        return " · ".join(changes[:2]) + (f" · and {len(changes) - 2} more" if len(changes) > 2 else "")
    rows = ((meta.get("mine") or {}).get("rows")) or []
    if rows:
        return " · ".join(f"{r[0]}: {r[1]}" for r in rows[:2]) + (f" · and {len(rows) - 2} more" if len(rows) > 2 else "")
    if meta.get("note"):
        return str(meta["note"])
    parts = []
    t = e.target_label
    if e.target_type == "Automation" and t:
        return f"“{t}”"
    if t and t.lower() not in (e.verb or "").lower() and not (e.client_id and t == e.client.full_name):
        parts.append(t)
    if meta.get("sets_planned"):
        parts.append(f"{meta.get('sets_done', 0)} of {meta['sets_planned']} sets")
    if meta.get("seconds"):
        parts.append(_mins(meta["seconds"]))
    if meta.get("volume_kg"):
        parts.append(units.w_volume(Decimal(str(meta["volume_kg"]))))
    return " · ".join(parts)


_WEEKDAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]


def _clock(hhmm):
    try:
        h, m = (int(x) for x in str(hhmm or "09:00").split(":")[:2])
    except ValueError:
        return str(hhmm)
    return f"{(h % 12) or 12}:{m:02d} {'am' if h < 12 else 'pm'}"


def automation_when(a):
    """When it sends, in words, like its row on the Automations page: "On Mon, 14 Dec 2026 at 5:43 pm"."""
    from datetime import date

    cfg = a.trigger_config or {}
    t = a.trigger
    at = _clock(cfg.get("time"))
    if t == "on_date":
        try:
            d = dfmt(date.fromisoformat(str(cfg.get("date"))), "%a, %-d %b %Y")
        except ValueError:
            d = str(cfg.get("date") or "a date")
        return f"On {d} at {at}"
    if t == "every_day":
        return f"Every day at {at}"
    if t == "every_week":
        return f"Every {_WEEKDAYS[int(cfg.get('weekday', 6)) % 7]} at {at}"
    if t == "birthday":
        return f"On the client's birthday at {at}"
    return a.get_trigger_display() if t else "No trigger yet"


def _automation(pk):
    """Automation lines (created / turned on / off, Probid 15 Dec 2026): what the automation is now."""
    from apps.automations.models import Automation

    a = Automation.all_objects.filter(pk=pk).select_related("scope_trainer").first()
    if a is None or a.deleted_at:
        return [], "This automation was deleted."
    names = {"push": "Push", "in_app": "In-app", "email": "Email"}
    chans = " + ".join(names.get(c, c) for c in (a.channels or [])) or "—"
    if a.audience == "pick":
        n = a.audience_clients.count()
        who = f"{n} picked {'person' if n == 1 else 'people'}"
    elif a.audience == "trainer" and a.scope_trainer_id:
        who = f"{a.scope_trainer.full_name}'s clients"
    else:
        who = a.get_audience_display()
    rows = [
        {"label": "Name", "value": a.name, "sub": ""},
        {"label": "Status now", "value": a.get_status_display(), "sub": ""},
        {"label": "Sends", "value": automation_when(a), "sub": ""},
        {"label": "Who gets it", "value": who, "sub": ""},
        {"label": "Channels", "value": chans, "sub": ""},
    ]
    if a.simple and a.title:
        rows.append({"label": "Title", "value": a.title, "sub": ""})
    if a.simple and a.body:
        # {{first_name}} → [first name], as on the automation page (each person gets their own name)
        import re

        body = re.sub(r"\{\{?\s*(\w+)\s*\}\}?", lambda m: f"[{m.group(1).replace('_', ' ')}]", a.body)
        rows.append({"label": "Message", "value": body[:300], "sub": ""})
    return [{"title": "Automation", "sub": "", "rows": rows}], ""


def build(e):
    """The sheet for one ActivityEvent."""
    from apps.checkins.models import Submission
    from apps.training.models import WorkoutLog

    when = timezone.localtime(e.created_at)
    out = {
        "id": str(e.id), "kind": e.kind, "title": f"{e.actor_label or 'System'} {e.verb}".strip(),
        "who": e.actor_label or ("Automation" if e.actor_type == "automation" else "System"),
        "when": when.isoformat(), "source": e.source,
        "change": {"from": e.change_from, "to": e.change_to} if (e.change_from or e.change_to) else None,
        "target": e.target_label,
        "client": {"id": str(e.client_id), "name": e.client.full_name} if e.client_id else None,
        "tab": "overview", "log": None, "stats": [], "sections": [], "note": (e.meta or {}).get("note", ""),
        "summary": summary(e),
    }
    stats, sections, note = [], [], ""
    if e.target_type == "WorkoutLog" and e.target_id:
        wl = WorkoutLog.objects.filter(pk=e.target_id).first()
        out.update(tab="logs", log="workouts")
        if wl is None:
            note = "This workout was deleted."
        else:
            stats, sections, note = _workout(wl)
    elif e.kind == "meal" and (e.meta or {}).get("date") and e.client_id:
        from datetime import date

        out.update(tab="logs", log="meals")
        stats, sections, note = _meal(e.client, date.fromisoformat(e.meta["date"]), e.meta.get("meal") or e.target_label)
    elif e.target_type == "Submission" and e.target_id:
        sub = Submission.objects.filter(pk=e.target_id).select_related("form").first()
        if sub is None:
            note = "This check-in was deleted."
        else:
            out.update(tab="logs", log="weekly" if sub.form_type == "weekly" else "daily")
            stats, sections, note = _checkin(sub)
    elif e.target_type == "Automation" and e.target_id:
        sections, note = _automation(e.target_id)
    elif e.kind == "plan" and e.client_id:
        out["tab"] = "plans"
    elif e.kind == "body" and e.client_id:
        out["tab"] = "progress"
    # The summary sentence says what / when / who / where; no "When / By / From" tiles any more (Probid 13 Dec).
    rows = ((e.meta or {}).get("mine") or {}).get("rows") or []
    if rows:  # a client's profile / preferences: each field, old → new
        sections.insert(0, {"title": "What changed", "sub": "", "rows": [
            {"label": str(r[0]), "value": str(r[1]), "sub": ""} for r in rows]})
    changes = [str(c) for c in ((e.meta or {}).get("changes") or [])]
    if changes:  # an edited workout (M73): what changed, old → new, first
        rows = []
        for c in changes:
            head, _, rest = c.partition(": ")
            rows.append({"label": head if rest else "", "value": rest or c, "sub": ""})
        sections.insert(0, {"title": "What changed", "sub": f"Version {(e.meta or {})['version']}" if (e.meta or {}).get("version") else "",
                            "rows": rows})
    out.update(stats=stats, sections=sections, note=note or out["note"])
    return out
