"""Account deletion (D-108). A client asks in More → Privacy → Delete account and has 14 days to cancel. The admin
can Delete now (types the client's name) or Keep account; after 14 days a nightly job deletes it. What stays: one
Activity log row with the name and the payments of their packages (amount, date, package), no other personal data."""
from datetime import timedelta

from celery import shared_task
from django.db import transaction
from django.utils import timezone

from apps.accounts.models import User
from apps.activity.services import log as activity_log
from apps.notifications.staff import coach_notice

GRACE_DAYS = 14


def deletes_on(user):
    """The day the nightly job deletes the account, or None."""
    if not user.deletion_requested_at:
        return None
    return (timezone.localtime(user.deletion_requested_at) + timedelta(days=GRACE_DAYS)).date()


def _payments(user):
    return [{"package": p.name, "amount_paid": str(p.amount_paid), "paid_on": p.paid_on.isoformat() if p.paid_on else None}
            for p in user.packages.exclude(amount_paid__isnull=True).order_by("start_date")]


def erase_client(user, *, by=None):
    """Delete the client and everything they logged. `by` is the admin (Delete now) or None (14 days passed)."""
    name = user.full_name
    cp = getattr(user, "client_profile", None)
    trainer = getattr(cp, "trainer", None) if cp else None
    how = "now, by the admin" if by else f"after {GRACE_DAYS} days"
    # the coach and the admin are told first, while the client still exists
    coach_notice(user, "client_deleted", f"{name}’s account was deleted",
                 f"Deleted {how}, as they asked. Their logs and photos are gone.", owners=True, push=True)
    meta = {"payments": _payments(user), "asked_on": user.deletion_requested_at.isoformat()
            if user.deletion_requested_at else None}
    with transaction.atomic():
        user.delete()
    meta["when"] = "admin" if by else f"after {GRACE_DAYS} days"
    activity_log("deleted the account of", "client", actor=by,
                 target_label=name, trainer=trainer if trainer and trainer.is_active else None, meta=meta, now=True)
    return name


@shared_task
def purge_deletion_requests():
    """03:30: clients whose request is 14 days old are deleted."""
    cutoff = timezone.now() - timedelta(days=GRACE_DAYS)
    n = 0
    for u in User.objects.filter(role="client", deletion_requested_at__lte=cutoff):
        erase_client(u)
        n += 1
    return n
