"""Probid 30 Nov: the open exercises dataset is imported as data only; media only with --media-base (licence)."""
import json

from django.core.management import call_command

from apps.training.models import Exercise

ROWS = [
    {"id": "9001", "name": "zz test curl", "body_part": "upper arms", "equipment": "dumbbell", "target": "biceps",
     "secondary_muscles": ["forearms"], "instruction_steps": {"en": ["Stand tall.", "Curl up."]},
     "gif_url": "videos/9001-x.gif"},
    {"id": "9002", "name": "zz test push-up", "body_part": "chest", "equipment": "body weight", "target": "pectorals",
     "secondary_muscles": [], "instructions": {"en": "Plank. Lower. Push up"}},
]


def test_import_data_only_then_media_with_licence(tmp_path, db):
    p = tmp_path / "ex.json"
    p.write_text(json.dumps(ROWS))
    call_command("import_exercise_dataset", str(p))
    c = Exercise.objects.get(name="Zz Test Curl")
    assert c.muscle_group == "arms" and c.equipment == "dumbbell" and c.primary_muscle == "Biceps"
    assert c.how_to == ["Stand tall.", "Curl up."] and c.also_works[0]["muscle"] == "Forearms"
    assert c.dataset_id == "9001" and c.gif_url == "" and c.credit == ""  # no media without a licence
    pu = Exercise.objects.get(name="Zz Test Push-up")
    assert pu.log_type == "bodyweight_reps" and pu.how_to
    call_command("import_exercise_dataset", str(p), media_base="https://cdn.example.com/ds/")
    c.refresh_from_db()
    assert c.gif_url == "https://cdn.example.com/ds/videos/9001-x.gif" and "Gym visual" in c.credit
    assert Exercise.objects.filter(name="Zz Test Curl").count() == 1  # run twice, no duplicates
