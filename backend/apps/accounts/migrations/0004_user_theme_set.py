from django.db import migrations, models


def mark_own_choices(apps, schema_editor):
    """Someone whose theme differs from the gym's default picked it themselves: keep it. Everyone else now
    follows Settings → Branding → Default theme (D-119)."""
    User = apps.get_model("accounts", "User")
    GymSettings = apps.get_model("gym", "GymSettings")
    g = GymSettings.objects.filter(pk=1).first()
    default = g.theme if g else "light"
    User.objects.exclude(theme=default).update(theme_set=True)


class Migration(migrations.Migration):

    dependencies = [
        ("accounts", "0003_problem_report_errors"),
        ("gym", "0006_legal_pages"),
    ]

    operations = [
        migrations.AddField(
            model_name="user",
            name="theme_set",
            field=models.BooleanField(default=False),
        ),
        migrations.RunPython(mark_own_choices, migrations.RunPython.noop),
    ]
