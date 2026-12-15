"""Probid 14 Dec 2026: a message's picture (template / automation) shows in the notification lists and in the push,
not only in the email."""
import json

from django.contrib.auth import get_user_model
from django.core.files.base import ContentFile
from django.core.files.storage import default_storage

from apps.notifications import providers
from apps.notifications.services import send_text

PATH = "message-images/test-notice.png"


def _picture():
    if not default_storage.exists(PATH):
        default_storage.save(PATH, ContentFile(b"png"))
    return PATH


def test_off_by_default_lists_give_no_picture(client_user, django_capture_on_commit_callbacks):
    """Probid 15 Dec 2026: keep the feature in the code, but do not show it yet."""
    riya = get_user_model().objects.get(email="riya@example.com")
    with django_capture_on_commit_callbacks(execute=True):
        send_text(riya, "Hi", "Pic", channels=["in_app"], data={"image": _picture()})
    assert client_user.get("/api/v1/notifications/").json()["results"][0]["image_url"] == ""
    assert client_user.get("/api/v1/me/home/").json()["notices"][0]["image_url"] == ""


def test_lists_give_the_picture_link(client_user, settings, django_capture_on_commit_callbacks):
    settings.NOTIFICATION_PICTURES = True
    riya = get_user_model().objects.get(email="riya@example.com")
    with django_capture_on_commit_callbacks(execute=True):
        send_text(riya, "Hello {{first_name}}", "Look at this", channels=["in_app"], data={"image": _picture()})
    row = client_user.get("/api/v1/notifications/").json()["results"][0]
    assert row["title"] == "Hello Riya" and row["image_url"].endswith(PATH)
    home = client_user.get("/api/v1/me/home/").json()
    assert home["notices"][0]["image_url"].endswith(PATH)
    send_text(riya, "No picture", "", channels=["in_app"])
    assert client_user.get("/api/v1/notifications/").json()["results"][0]["image_url"] == ""


def test_push_carries_an_https_picture(settings, monkeypatch):
    settings.PUSH_PROVIDER = "fcm"
    settings.FRONTEND_URL = "https://twv.example"
    sent = {}
    monkeypatch.setattr(providers, "fcm_project_id", lambda: "p")
    monkeypatch.setattr(providers, "_fcm_access_token", lambda: "t")

    class R:
        status_code = 200

        def json(self):
            return {"name": "ok"}

    def post(url, json=None, **kw):
        sent.update(json["message"])
        return R()

    monkeypatch.setattr(providers.httpx, "post", post)
    providers.send_push("tok", "Hi", "Body", {"route": "/train"}, image="https://twv.example/media/a.png")
    assert sent["notification"]["image"] == "https://twv.example/media/a.png"
    assert sent["apns"]["fcm_options"]["image"] and sent["apns"]["payload"]["aps"]["mutable-content"] == 1
    assert sent["webpush"]["notification"]["image"]
    sent.clear()
    providers.send_push("tok", "Hi", "Body", {}, image="javascript:x")
    assert "image" not in sent["notification"] and "fcm_options" not in sent["apns"]
    assert json.dumps(sent)
