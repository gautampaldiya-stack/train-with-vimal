"""Tracker N9 (Probid 1 Dec): every active client with a running workout or meal plan gets an Active package for
those plans, from the plan's own start date (best effort). Clients with no plan get none; `manage.py
packages_report` lists them."""
from datetime import timedelta

from django.db import migrations
from django.utils import timezone


def convert(apps, schema_editor):
    User = apps.get_model("accounts", "User")
    ClientPackage = apps.get_model("packages", "ClientPackage")
    ProgramAssignment = apps.get_model("training", "ProgramAssignment")
    MealPlanAssignment = apps.get_model("nutrition", "MealPlanAssignment")
    SupplementAssignment = apps.get_model("habits", "SupplementAssignment")
    HabitAssignment = apps.get_model("habits", "HabitAssignment")
    ClientProfile = apps.get_model("clients", "ClientProfile")
    today = timezone.localdate()
    for client in User.objects.filter(role="client", status="active"):
        if ClientPackage.objects.filter(client=client).exists():
            continue
        pa = (ProgramAssignment.objects.filter(client=client, status="active").select_related("program", "custom_program")
              .order_by("-start_date").first())
        ma = MealPlanAssignment.objects.filter(client=client, status="active").select_related("plan") \
            .order_by("-start_date").first()
        if pa is None and ma is None:
            continue
        cp = ClientProfile.objects.filter(user=client).first()
        prog = (pa.custom_program or pa.program) if pa else None
        start = min([x.start_date for x in (pa, ma) if x is not None])
        if pa is not None and pa.end_date:
            end = pa.end_date
        elif cp is not None and cp.package_ends_on and cp.package_ends_on >= today:
            end = cp.package_ends_on
        else:
            end = start + timedelta(weeks=prog.weeks if prog else 12) - timedelta(days=1)
        if end < today:
            end = today + timedelta(days=27)
        weeks = max(1, min(52, ((end - start).days + 7) // 7))
        name = (cp.package_name if cp is not None and cp.package_name else (prog.name if prog else ma.plan.name))
        sa = SupplementAssignment.objects.filter(client=client, active=True).order_by("-start_date").first()
        ClientPackage.objects.create(
            client=client, name=name[:80], weeks=weeks, start_date=start, end_date=end, state="on",
            program_assignment=pa, meal_assignment=ma, supplement_assignment=sa, started=True, converted=True,
            program=pa.program if pa else None, meal_plan=ma.plan if ma else None, supplement_plan=sa.plan if sa else None,
            habit_ids=[str(h) for h in HabitAssignment.objects.filter(client=client, active=True)
                       .values_list("habit_id", flat=True)],
            notify=False, note="Made from the plans the client already had")
        if cp is not None:
            cp.package_name, cp.package_ends_on = name[:80], end
            cp.save(update_fields=["package_name", "package_ends_on"])


class Migration(migrations.Migration):

    dependencies = [
        ("packages", "0001_initial"),
        ("clients", "0013_main_links_once"),
    ]

    operations = [migrations.RunPython(convert, migrations.RunPython.noop)]
