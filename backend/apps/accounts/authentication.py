from django.core.cache import cache
from django.utils import timezone
from rest_framework import exceptions
from rest_framework.authentication import BaseAuthentication
from rest_framework_simplejwt.authentication import JWTAuthentication

from apps.common import units

from .models import UserSession

SEEN_EVERY_SECONDS = 60


class SessionJWTAuthentication(JWTAuthentication):
    """JWT auth that also checks the device session was not logged out
    ("Log out" / "Log out of all others" take effect right away, not after the token expires)."""

    def get_user(self, validated_token):
        user = super().get_user(validated_token)
        sid = validated_token.get("sid")
        if sid:
            key = f"sess-revoked:{sid}"
            revoked = cache.get(key)
            if revoked is None:
                revoked = not UserSession.objects.filter(id=sid, revoked_at__isnull=True).exists()
                cache.set(key, revoked, 30)
            if revoked:
                raise exceptions.AuthenticationFailed("You were logged out on this device.", code="session_revoked")
            seen_key = f"sess-seen:{sid}"
            if not cache.get(seen_key):
                now = timezone.now()
                UserSession.objects.filter(id=sid).update(last_active_at=now)
                type(user).objects.filter(pk=user.pk).update(last_seen_at=now)
                cache.set(seen_key, 1, SEEN_EVERY_SECONDS)
        units.set_reader(user)  # words the server writes use this person's units (D-105)
        return user


def forget_session_cache(session_ids):
    cache.delete_many([f"sess-revoked:{s}" for s in session_ids])


class WidgetTokenAuthentication(BaseAuthentication):
    """`Authorization: Widget <key>` from the phone home-screen widgets (D-125). Only the widget views accept it.
    The key dies with its login session, and only an active client account gets in."""

    keyword = "Widget"

    def authenticate(self, request):
        header = request.headers.get("Authorization", "")
        if not header.startswith(self.keyword + " "):
            return None
        user, token = widget_user(header[len(self.keyword) + 1:].strip())
        if user is None:
            raise exceptions.AuthenticationFailed("Open the app and sign in again.", code="widget_signed_out")
        if not token.last_used_at or (timezone.now() - token.last_used_at).total_seconds() > SEEN_EVERY_SECONDS:
            type(token).objects.filter(pk=token.pk).update(last_used_at=timezone.now())
        units.set_reader(user)
        return user, token

    def authenticate_header(self, request):
        return self.keyword


def widget_user(raw):
    """(user, WidgetToken) for a widget key, or (None, None) when it is unknown, its session is logged out, or the
    account is not an active client."""
    import hashlib

    from .models import AccountStatus, Role, WidgetToken

    if not raw or len(raw) > 200:
        return None, None
    t = (WidgetToken.objects.select_related("user", "session")
         .filter(token_hash=hashlib.sha256(raw.encode()).hexdigest()).first())
    if t is None or t.session.revoked_at is not None:
        return None, None
    u = t.user
    if not (u.is_active and u.status == AccountStatus.ACTIVE and u.role == Role.CLIENT):
        return None, None
    return u, t
