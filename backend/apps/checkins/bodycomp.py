"""Estimated body composition from the weekly measurements (the gym's spec, Probid 30 Nov).

US Navy formula, measurements in inches (stored in cm, converted here), height from the client profile:
  men:   BF% = a·log10(waist − neck) − b·log10(height) + c        (86.010, 70.041, 36.76)
  women: BF% = a·log10(waist + hip − neck) − b·log10(height) + c  (163.205, 97.684, −78.387)
The spec's women constant −104.912 is the centimetre form of the same formula (cm in, same answer); with inches
it gives ~2 %, so the inch constant −78.387 is used (both give 28.2 % for 72/98/32 cm at 163 cm).
Fat mass = weight × BF% / 100; lean body mass = weight − fat mass (water, bone, organs too: never "muscle").
The coefficients live in GymSettings.body_fat_formula, so they can change without a new app build.
These are estimates and are labelled so."""
import math

DEFAULT_FORMULA = {
    "male": {"a": 86.010, "b": 70.041, "c": 36.76},
    "female": {"a": 163.205, "b": 97.684, "c": -78.387},
}


def formula():
    from apps.gym.models import GymSettings

    f = GymSettings.objects.values_list("body_fat_formula", flat=True).first() or {}
    out = {}
    for sex, base in DEFAULT_FORMULA.items():
        got = f.get(sex) if isinstance(f, dict) else None
        out[sex] = {k: float(got[k]) if isinstance(got, dict) and isinstance(got.get(k), (int, float)) else v
                    for k, v in base.items()}
    return out


def body_fat_pct(sex, height_cm, waist_cm, neck_cm, hips_cm=None, coeffs=None):
    """Estimated body fat % (1 decimal), or None when something is missing or the numbers can't be right."""
    if sex not in ("male", "female") or not height_cm or not waist_cm or not neck_cm:
        return None
    k = (coeffs or formula())[sex]
    inch = 2.54
    h, w, n = float(height_cm) / inch, float(waist_cm) / inch, float(neck_cm) / inch
    if sex == "male":
        span = w - n
    else:
        if not hips_cm:
            return None
        span = w + float(hips_cm) / inch - n
    if span <= 0 or h <= 0:
        return None
    bf = k["a"] * math.log10(span) - k["b"] * math.log10(h) + k["c"]
    return round(bf, 1) if 2 <= bf <= 70 else None


def masses(weight_kg, bf):
    """(fat mass, lean mass) in kg, 2 decimals."""
    if weight_kg is None or bf is None:
        return None, None
    fat = round(float(weight_kg) * bf / 100, 2)
    return fat, round(float(weight_kg) - fat, 2)


def for_values(client, values):
    """Body fat % for one measurement row ({waist, neck, hips} in cm) of this client, or None."""
    cp = getattr(client, "client_profile", None)
    return body_fat_pct(getattr(client, "gender", ""), getattr(cp, "height_cm", None), values.get("waist"),
                        values.get("neck"), values.get("hips"))


def needs(client):
    """The measurements the formula needs for this client (neck and waist; hips too for women)."""
    return ["waist", "neck", "hips"] if getattr(client, "gender", "") == "female" else ["waist", "neck"]


def card(client, day):
    """The weekly check-in's "Body composition": the latest measurements on or before [day] with body fat, the
    weight on or before that day, and the change from the entry before. None when nothing can be worked out."""
    from .models import Measurement, WeightLog

    rows = [m for m in Measurement.objects.filter(client=client, date__lte=day).order_by("-date")[:30]
            if m.values.get("body_fat") is not None][:2]

    def one(m):
        w = WeightLog.objects.filter(client=client, date__lte=m.date).order_by("-date").values_list(
            "weight_kg", flat=True).first()
        bf = float(m.values["body_fat"])
        fat, lean = masses(w, bf)
        return {"date": m.date, "body_fat": bf, "fat_kg": fat, "lean_kg": lean,
                "weight_kg": float(w) if w is not None else None}

    if not rows:
        cp = getattr(client, "client_profile", None)
        missing = [k for k in needs(client)]
        if not getattr(cp, "height_cm", None):
            missing.append("height")
        if getattr(client, "gender", "") not in ("male", "female"):
            missing.append("sex")
        return {"now": None, "previous": None, "change": None, "missing": missing}
    now = one(rows[0])
    prev = one(rows[1]) if len(rows) > 1 else None

    def diff(k):
        return round(now[k] - prev[k], 2) if prev and now[k] is not None and prev[k] is not None else None

    return {"now": now, "previous": prev, "missing": [],
            "change": {k: diff(k) for k in ("body_fat", "fat_kg", "lean_kg")} if prev else None}
