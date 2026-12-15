"""Pictures in messages (Probid 12 Dec 2026, D-119): uploaded once, kept as a storage path on a message template or
a one-page automation, and shown in the email under the heading."""
import uuid

from django.conf import settings
from django.core.files.storage import default_storage
from rest_framework import serializers

from apps.common.validators import IMAGE_EXTENSIONS

FOLDER = "message-images/"
MAX_MB = 5


def save_image(f):
    ext = f.name.rsplit(".", 1)[-1].lower() if "." in f.name else ""
    if ext not in IMAGE_EXTENSIONS:
        raise serializers.ValidationError({"image": ["Use a JPG, PNG or WebP picture."]})
    if f.size > MAX_MB * 1024 * 1024:
        raise serializers.ValidationError({"image": [f"The picture can be at most {MAX_MB} MB."]})
    try:
        from PIL import Image

        Image.open(f).verify()
        f.seek(0)
    except Exception:
        raise serializers.ValidationError({"image": ["This file is not a picture."]})
    return default_storage.save(f"{FOLDER}{uuid.uuid4().hex}.{ext}", f)


def check_path(v):
    """Only a picture uploaded through message-images/ (no other file of the server)."""
    v = (v or "").strip()
    if not v:
        return ""
    if not v.startswith(FOLDER) or ".." in v or "/" in v[len(FOLDER):] or not default_storage.exists(v):
        raise serializers.ValidationError("Upload the picture again.")
    return v


def url(path, request=None):
    """Full link to the picture ("" when none). Emails need https and the site address."""
    if not path:
        return ""
    rel = default_storage.url(path)
    if rel.startswith("http"):
        return rel
    if request is not None:
        return request.build_absolute_uri(rel if rel.startswith("/") else "/" + rel)
    base = (settings.FRONTEND_URL or "").rstrip("/")
    return f"{base}{rel if rel.startswith('/') else '/' + rel}" if base else ""


def notice_url(path, request=None):
    """The picture link for notification lists and push: "" while NOTIFICATION_PICTURES is off (Probid 15 Dec 2026:
    keep the code, do not show it yet). The email always has its picture (url)."""
    return url(path, request) if getattr(settings, "NOTIFICATION_PICTURES", False) else ""
