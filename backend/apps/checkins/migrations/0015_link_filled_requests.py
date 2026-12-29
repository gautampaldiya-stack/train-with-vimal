"""A coach's "Send now" copy of a form was marked filled when the client sent the same form the normal way, but the
check-in was not linked to it, so Client profile → Forms showed "Filled" with no answers (Probid 29 Dec). Link each
such request to the check-in sent last before its filled time (a few minutes after, or up to 3 days before when it waited in the offline outbox)."""
from datetime import timedelta

from django.db import migrations


def link(apps, schema_editor):
    FormRequest = apps.get_model("checkins", "FormRequest")
    Submission = apps.get_model("checkins", "Submission")
    for r in FormRequest.objects.filter(filled_at__isnull=False, submissions__isnull=True):
        sub = (Submission.objects.filter(client_id=r.client_id, form_id=r.form_id, request__isnull=True,
                                         created_at__range=(r.filled_at - timedelta(days=3),
                                                            r.filled_at + timedelta(minutes=5)))
               .order_by("-created_at").first())
        if sub is not None:
            sub.request_id = r.id
            sub.save(update_fields=["request"])


class Migration(migrations.Migration):
    dependencies = [("checkins", "0014_whole_number_answers")]
    operations = [migrations.RunPython(link, migrations.RunPython.noop)]
