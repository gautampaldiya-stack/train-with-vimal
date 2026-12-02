"""Tracker 78 (Probid 1 Dec): main links are made when a trainer is added, never on a read. This gives every
active trainer and Vimal who has none yet their main link once; after that Vimal may delete any of them."""

import random
import re

from django.db import migrations


def make_main_links(apps, schema_editor):
    User = apps.get_model("accounts", "User")
    InviteLink = apps.get_model("clients", "InviteLink")
    have = set(InviteLink.objects.filter(is_main=True, deleted_at__isnull=True).values_list("trainer_id", flat=True))
    people = User.objects.filter(role="admin") | User.objects.filter(role="trainer", status="active")
    for u in people.distinct():
        if u.id in have:
            continue
        base = re.sub(r"[^A-Z]", "", ((u.full_name or "").split() or ["TWV"])[0].upper())[:6] or "TWV"
        code = f"{base}-{random.randint(1000, 9999)}"
        while InviteLink.objects.filter(code=code).exists():
            code = f"{base}-{random.randint(10000, 99999)}"
        InviteLink.objects.create(trainer=u, is_main=True, code=code, needs_approval=True, label="", created_by=u)


class Migration(migrations.Migration):

    dependencies = [
        ("clients", "0012_invite_link_main"),
        ("accounts", "0001_initial"),
    ]

    operations = [migrations.RunPython(make_main_links, migrations.RunPython.noop)]
