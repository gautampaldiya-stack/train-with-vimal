"""Import the open exercises dataset (github.com/hasaneyldrm/exercises-dataset) into the exercise library.

The data (names, muscles, equipment, instructions) is MIT: new exercises are added as built-in ones and existing
ones (same name) only get what they are missing. The GIFs / pictures are © Gym visual and are NOT licensed by the
repo: --media-base sets each exercise's gif_url only when Gym visual's licence is in hand (Probid 30 Nov).

    python manage.py import_exercise_dataset [path-or-url to exercises.json] [--media-base https://cdn/.../] [--dry-run]
"""
import json
import urllib.request

from django.core.management.base import BaseCommand
from django.db import transaction

from apps.training.models import Exercise

URL = "https://raw.githubusercontent.com/hasaneyldrm/exercises-dataset/main/data/exercises.json"
SOURCE = "From the open exercises dataset (github.com/hasaneyldrm/exercises-dataset, MIT)"
MEDIA_CREDIT = "© Gym visual — https://gymvisual.com/"

GROUP = {"upper arms": "arms", "lower arms": "arms", "upper legs": "legs", "lower legs": "legs", "back": "back",
         "waist": "core", "chest": "chest", "shoulders": "shoulders", "cardio": "cardio", "neck": "shoulders"}
EQUIP = {"barbell": "barbell", "ez barbell": "barbell", "olympic barbell": "barbell", "trap bar": "barbell",
         "dumbbell": "dumbbell", "cable": "cable", "rope": "cable", "body weight": "bodyweight",
         "assisted": "bodyweight", "weighted": "bodyweight", "kettlebell": "kettlebell", "band": "band",
         "resistance band": "band", "leverage machine": "machine", "smith machine": "machine",
         "sled machine": "machine", "stationary bike": "machine", "elliptical machine": "machine",
         "stepmill machine": "machine", "skierg machine": "machine", "upper body ergometer": "machine"}
MUSCLE = {"pectorals": "Pectorals", "delts": "Shoulders", "abs": "Abs", "lats": "Lats", "upper back": "Upper back",
          "quads": "Quads", "cardiovascular system": "Cardio", "spine": "Lower back", "traps": "Traps"}


def _title(s):
    return " ".join(w if any(c.isdigit() for c in w) else w[:1].upper() + w[1:] for w in s.split(" "))


def _muscle(s):
    return MUSCLE.get(s.lower(), _title(s))


class Command(BaseCommand):
    help = "Import exercises (data only) from the open exercises dataset."

    def add_arguments(self, parser):
        parser.add_argument("source", nargs="?", default=URL)
        parser.add_argument("--media-base", default="", help="Base URL of the licensed GIFs (only with a licence).")
        parser.add_argument("--dry-run", action="store_true")

    def handle(self, source, media_base, dry_run, **_):
        if source.startswith("http"):
            with urllib.request.urlopen(source, timeout=60) as r:  # noqa: S310 (fixed public URL or the admin's)
                rows = json.load(r)
        else:
            with open(source, encoding="utf-8") as f:
                rows = json.load(f)
        have = {e.name.lower(): e for e in Exercise.objects.all()}
        added = filled = 0
        with transaction.atomic():
            for x in rows:
                name = _title(str(x.get("name") or "").strip())[:120]
                if not name:
                    continue
                steps = [s.strip()[:300] for s in ((x.get("instruction_steps") or {}).get("en") or []) if s.strip()]
                if not steps and (x.get("instructions") or {}).get("en"):
                    steps = [s.strip()[:300] + "." for s in x["instructions"]["en"].split(". ") if s.strip()][:8]
                primary = _muscle(str(x.get("target") or ""))
                also = [{"muscle": _muscle(m), "level": "light", "note": ""}
                        for m in (x.get("secondary_muscles") or []) if _muscle(m) != primary][:6]
                group = GROUP.get(str(x.get("body_part") or ""), "core")
                equip = EQUIP.get(str(x.get("equipment") or ""), "other")
                log = "distance" if group == "cardio" else ("bodyweight_reps" if equip == "bodyweight" else "weight_reps")
                gif = (media_base.rstrip("/") + "/" + str(x.get("gif_url") or "").lstrip("/")) \
                    if media_base and x.get("gif_url") else ""
                e = have.get(name.lower())
                if e is None:
                    e = Exercise(name=name, muscle_group=group, primary_muscle=primary[:60], also_works=also,
                                 equipment=equip, level="intermediate", is_builtin=True, how_to=steps, log_type=log,
                                 default_reps="20 min" if log == "distance" else "8–12",
                                 dataset_id=str(x.get("id") or "")[:12])
                    added += 1
                else:
                    filled += 1
                    e.dataset_id = e.dataset_id or str(x.get("id") or "")[:12]
                    if not e.how_to:
                        e.how_to = steps
                    if not e.also_works:
                        e.also_works = also
                    if not e.primary_muscle:
                        e.primary_muscle = primary[:60]
                if gif:
                    e.gif_url, e.credit = gif, MEDIA_CREDIT
                if not dry_run:
                    e.save()
                have[name.lower()] = e
            if dry_run:
                transaction.set_rollback(True)
        self.stdout.write(f"{SOURCE}: {added} added, {filled} existing filled{' (dry run)' if dry_run else ''}.")
