"""D-107: the client app's light / dark theme and the gym's brand colour.

The client picks Light / Dark / Like my phone in More → Units & preferences (`auth/me` `theme`); the app reads the
brand colour from the public `gym/` endpoint, so it is right before log in too and the same for client and staff.
"""
from rest_framework.test import APIClient


def test_client_saves_dark_and_like_my_phone(client_user):
    for v in ("dark", "system", "light"):
        r = client_user.patch("/api/v1/auth/me/", {"theme": v}, format="json")
        assert r.status_code == 200 and r.json()["theme"] == v
        assert client_user.get("/api/v1/auth/me/").json()["theme"] == v


def test_unknown_theme_is_refused_in_the_error_shape(client_user):
    r = client_user.patch("/api/v1/auth/me/", {"theme": "blue"}, format="json")
    assert r.status_code == 400
    assert "theme" in r.json()["error"]["fields"]
    assert client_user.get("/api/v1/auth/me/").json()["theme"] != "blue"


def test_brand_colour_is_public_and_follows_apply(admin):
    anon = APIClient()
    assert anon.get("/api/v1/gym/").json()["accent_color"] == "#2563EB"
    admin.patch("/api/v1/settings/branding/", {"accent_color": "#e11d48"}, format="json")
    # a draft is not live: the apps keep the old colour until Apply
    assert anon.get("/api/v1/gym/").json()["accent_color"] == "#2563EB"
    admin.post("/api/v1/settings/branding/apply/")
    assert anon.get("/api/v1/gym/").json()["accent_color"] == "#E11D48"
    admin.post("/api/v1/settings/branding/reset/")
    assert anon.get("/api/v1/gym/").json()["accent_color"] == "#2563EB"


def test_only_the_admin_changes_the_brand_colour(trainer, client_user):
    for who in (trainer, client_user):
        assert who.patch("/api/v1/settings/branding/", {"accent_color": "#E11D48"}, format="json").status_code == 403
        assert who.post("/api/v1/settings/branding/apply/").status_code == 403


def test_coach_and_admin_save_their_own_theme(trainer, admin, client_user):
    """Part 2: coach and admin pick their own look in My profile → Account; it is theirs only."""
    before = client_user.get("/api/v1/auth/me/").json()["theme"]
    assert trainer.patch("/api/v1/auth/me/", {"theme": "dark"}, format="json").json()["theme"] == "dark"
    assert admin.patch("/api/v1/auth/me/", {"theme": "system"}, format="json").json()["theme"] == "system"
    assert trainer.get("/api/v1/auth/me/").json()["theme"] == "dark"
    assert client_user.get("/api/v1/auth/me/").json()["theme"] == before  # the client's own choice is untouched
