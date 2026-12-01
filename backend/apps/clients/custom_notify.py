"""Tracker O (Probid 1 Dec): Vimal or a coach writes a notification (title + message) and sends it to one client
(client profile → Send notification), to picked clients or to all of them (Clients list → Send notification).
Each one is a normal Notification (event `coach_message`): the client sees it in the bell and, with Push on, on the
phone. The history lists what was sent, newest first; a send to several clients is one row (same `batch`)."""

import uuid

from django.utils import timezone
from rest_framework import serializers

from apps.accounts.models import AccountStatus
from apps.activity.services import log as activity_log
from apps.notifications.models import Delivery, Notification
from apps.notifications.services import notify

EVENT = "coach_message"
CHANNELS = ("push", "in_app")
TITLE_MAX, BODY_MAX = 50, 500
MAX_PICKED = 500


class SendSerializer(serializers.Serializer):
    title = serializers.CharField(max_length=TITLE_MAX)
    body = serializers.CharField(max_length=BODY_MAX)
    channels = serializers.ListField(child=serializers.ChoiceField(choices=CHANNELS), min_length=1, max_length=2)
    # bulk only: the picked clients, or every client the sender can see
    clients = serializers.ListField(child=serializers.UUIDField(), required=False, max_length=MAX_PICKED)
    all = serializers.BooleanField(required=False, default=False)

    def validate_title(self, v):
        v = " ".join(v.split())
        if len(v) < 2:
            raise serializers.ValidationError("Write a title.")
        return v

    def validate_body(self, v):
        v = v.strip()
        if len(v) < 2:
            raise serializers.ValidationError("Write the message.")
        return v

    def validate_channels(self, v):
        return [c for c in CHANNELS if c in v]  # no repeats, fixed order


def send(clients, actor, data):
    """Sends to [clients] (already limited to the ones [actor] may see); returns how many got it."""
    clients = [c for c in clients if c.status == AccountStatus.ACTIVE]
    batch = str(uuid.uuid4())
    meta = {"route": "/home", "batch": batch, "channels": data["channels"], "count": len(clients)}
    notify(clients, EVENT, data["title"], data["body"], channels=data["channels"], actor=actor, data=meta)
    for c in clients[:50]:  # the activity feed gets the first ones by name, not 500 rows
        activity_log("sent a notification", "client", actor=actor, target=c, target_label=c.full_name, client=c,
                     meta={"title": data["title"]})
    return len(clients)


def _row(n, per_client=None):
    d = n.data or {}
    row = {"id": str(n.id), "batch": d.get("batch") or str(n.id), "title": n.title, "body": n.body,
           "channels": d.get("channels") or (["in_app"] if n.in_app else ["push"]), "count": d.get("count", 1),
           "sent_at": n.created_at, "sent_by": n.actor.full_name if n.actor_id else ""}
    if per_client is not None:
        row["read"] = n.read_at is not None
        dl = {x.channel: x.status for x in per_client}
        row["push"] = dl.get("push", "")  # sent / delivered / skipped (no phone) / failed
    return row


def history_for(client, limit=50):
    rows = list(Notification.objects.filter(recipient=client, event=EVENT).select_related("actor")[:limit])
    dels = {}
    for x in Delivery.objects.filter(notification__in=rows):
        dels.setdefault(x.notification_id, []).append(x)
    return [_row(n, dels.get(n.id, [])) for n in rows]


def history_all(visible, limit=50):
    """Sends of the clients [visible] can reach, one row per batch."""
    out, seen = [], set()
    since = timezone.now() - timezone.timedelta(days=180)
    qs = Notification.objects.filter(event=EVENT, recipient__in=visible, created_at__gte=since).select_related(
        "actor", "recipient")
    for n in qs[:2000]:
        b = (n.data or {}).get("batch") or str(n.id)
        if b in seen:
            continue
        seen.add(b)
        row = _row(n)
        if row["count"] == 1:
            row["client"] = n.recipient.full_name
        out.append(row)
        if len(out) >= limit:
            break
    return out
