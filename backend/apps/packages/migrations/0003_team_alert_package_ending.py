"""Team alerts gets a "Package ending" row (15 / 10 / 5 days before a package ends, D-97)."""
from django.db import migrations


def add(apps, schema_editor):
    TeamAlertSetting = apps.get_model("notifications", "TeamAlertSetting")
    TeamAlertSetting.objects.get_or_create(event="package_ending", defaults={
        "channels": {"email": False, "push": True, "whatsapp": False, "in_app": True}})


class Migration(migrations.Migration):

    dependencies = [("packages", "0002_packages_from_current_plans"), ("notifications", "0007_team_alert_package_ending_choice")]

    operations = [migrations.RunPython(add, migrations.RunPython.noop)]
