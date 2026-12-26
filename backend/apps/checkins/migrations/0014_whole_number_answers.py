"""Whole-number answers stored as whole numbers (Probid 23 Dec 2026): Steps and Number questions set to "Whole
number" were saved as 8500.0 and showed "8500.0" to the client and the coach. Data only, safe to run again."""

from django.db import migrations
from django.db.models import Q


def whole_answers(apps, schema_editor):
    Answer = apps.get_model("checkins", "Answer")
    rows = Answer.objects.filter(question__type="number").filter(
        Q(question__metric="steps") | Q(question__settings__decimals=False))
    for a in rows.iterator():
        v = a.value
        if isinstance(v, float) and v.is_integer():
            a.value = int(v)
            a.save(update_fields=["value"])


class Migration(migrations.Migration):
    dependencies = [("checkins", "0013_weight_two_decimals")]

    operations = [migrations.RunPython(whole_answers, migrations.RunPython.noop)]
