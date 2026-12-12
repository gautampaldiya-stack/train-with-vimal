"""Template variables. Plain string replacement only (no template engine), so text an
admin types can never run code."""
import re

from django.conf import settings
from django.utils import timezone
from apps.common.utils import dfmt

VARIABLES = ["first_name", "coach_name", "gym_name", "package_name", "date"]
_VAR_RE = re.compile(r"\{\{\s*([a-z_]+)\s*\}\}")


def _gym_name():
    """Settings → Gym profile name (Probid 12 Dec 2026: {{gym_name}} is the coaching name set there)."""
    from apps.gym.models import GymSettings

    return GymSettings.load().name or settings.APP_NAME


def context_for(user, extra=None):
    profile = getattr(user, "client_profile", None)
    trainer = getattr(profile, "trainer", None) if profile else None
    ctx = {
        "first_name": user.first_name,
        # a trainer who gets an automation message (D-119) is their own coach in it
        "coach_name": trainer.full_name if trainer else (user.full_name if user.role in ("trainer", "admin") else ""),
        "gym_name": _gym_name(),
        "package_name": getattr(profile, "package_name", "") if profile else "",
        "date": dfmt(timezone.localdate(), "%a, %-d %b"),
    }
    ctx.update(extra or {})
    return ctx


def render(text, ctx):
    return _VAR_RE.sub(lambda m: str(ctx.get(m.group(1), m.group(0))), text or "")
