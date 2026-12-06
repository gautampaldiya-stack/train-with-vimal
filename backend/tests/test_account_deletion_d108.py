"""D-108: account deletion. The client asks (14 days to cancel), the admin can Delete now or Keep account, and a
nightly job deletes accounts whose request is 14 days old. One Activity log row keeps the name and payments."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.activity.models import ActivityEvent
from apps.clients.deletion import purge_deletion_requests
from apps.notifications.models import Notification


def _ask(client_user):
    assert client_user.post("/api/v1/auth/account/delete/").status_code == 200


def _riya():
    return User.objects.get(email="riya@example.com")


def test_admin_sees_the_request_and_deletes_now_with_the_name(client_user, admin):
    _ask(client_user)
    riya = _riya()
    row = admin.get(f"/api/v1/clients/{riya.id}/").json()
    assert row["deletion_requested_at"] and row["deletes_on"]
    url = f"/api/v1/clients/{riya.id}/erase/"
    r = admin.post(url, {"confirm": "Riya"}, format="json")
    assert r.status_code == 400 and "confirm" in r.json()["error"]["fields"]
    assert admin.post(url, {"confirm": "  riya   sharma "}, format="json").status_code == 204
    assert not User.objects.filter(email="riya@example.com").exists()
    ev = ActivityEvent.objects.filter(verb="deleted the account of", target_label="Riya Sharma").get()
    assert ev.meta["when"] == "admin" and "payments" in ev.meta and ev.client_id is None


def test_delete_now_needs_a_request_and_only_the_admin(client_user, admin, trainer):
    riya = _riya()
    assert admin.post(f"/api/v1/clients/{riya.id}/erase/", {"confirm": "Riya Sharma"}, format="json").status_code == 400
    _ask(client_user)
    assert trainer.post(f"/api/v1/clients/{riya.id}/erase/", {"confirm": "Riya Sharma"}, format="json").status_code == 403
    assert trainer.post(f"/api/v1/clients/{riya.id}/keep/").status_code == 403
    assert User.objects.filter(id=riya.id).exists()


def test_keep_account_cancels_and_tells_the_client(client_user, admin):
    _ask(client_user)
    riya = _riya()
    r = admin.post(f"/api/v1/clients/{riya.id}/keep/")
    assert r.status_code == 200 and r.json()["deletion_requested_at"] is None
    assert Notification.objects.filter(recipient=riya, title="Your account stays").exists()
    assert admin.post(f"/api/v1/clients/{riya.id}/keep/").status_code == 400


def test_nightly_job_deletes_after_14_days_only(client_user, admin):
    _ask(client_user)
    User.objects.filter(email="riya@example.com").update(deletion_requested_at=timezone.now() - timedelta(days=13))
    assert purge_deletion_requests() == 0
    User.objects.filter(email="riya@example.com").update(deletion_requested_at=timezone.now() - timedelta(days=14, minutes=1))
    assert purge_deletion_requests() == 1
    assert not User.objects.filter(email="riya@example.com").exists()
    assert ActivityEvent.objects.filter(target_label="Riya Sharma", meta__when="after 14 days").exists()


def test_trainer_asks_the_owner_and_the_owner_account_cannot(trainer, admin):
    """Store rule (6 Dec): every account can ask from inside the app. A trainer's request goes to the owner and
    nothing is deleted by the job; the owner's own account is the gym."""
    r = trainer.post("/api/v1/auth/account/delete/")
    assert r.status_code == 200 and r.json()["grace_days"] is None
    aman = User.objects.get(role="trainer", deletion_requested_at__isnull=False)
    n = Notification.objects.filter(event="trainer_deletion").get()
    assert n.recipient.role == "admin" and aman.full_name in n.title and n.data["route"] == "/trainers"
    aman.deletion_requested_at = timezone.now() - timedelta(days=30)
    aman.save(update_fields=["deletion_requested_at"])
    purge_deletion_requests()
    assert User.objects.filter(pk=aman.pk).exists()
    assert trainer.delete("/api/v1/auth/account/delete/").status_code == 204
    assert User.objects.get(pk=aman.pk).deletion_requested_at is None
    r = admin.post("/api/v1/auth/account/delete/")
    assert r.status_code == 403 and r.json()["error"]["code"] == "not_allowed"
