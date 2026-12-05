"""Probid 5 Dec: Privacy policy and Terms of use are full pages; the admin edits their text."""
from django.utils import timezone
from rest_framework.test import APIClient

L = "/api/v1/legal/"


def test_pages_are_public_with_default_text(db):
    anon = APIClient(HTTP_HOST="localhost")
    for kind, title in (("privacy", "Privacy policy"), ("terms", "Terms of use")):
        r = anon.get(f"{L}{kind}/")
        assert r.status_code == 200, r.content
        d = r.json()
        assert d["title"] == title and d["body"].startswith("## ")
    assert anon.get(f"{L}cookies/").status_code == 404


def test_only_the_admin_edits_and_everyone_sees_it(admin, trainer, client_user):
    body = "## Hello\nOur new privacy text.\n\n- one\n- two"
    assert client_user.put(f"{L}privacy/", {"body": body}, format="json").status_code == 403
    assert trainer.put(f"{L}privacy/", {"body": body}, format="json").status_code == 403
    r = admin.put(f"{L}privacy/", {"body": "  " + body + "\r\n"}, format="json")
    assert r.status_code == 200, r.content
    assert r.json()["body"] == body and r.json()["updated"] == timezone.localdate().isoformat()
    # the client and the coach read the same text
    assert client_user.get(f"{L}privacy/").json()["body"] == body
    assert trainer.get(f"{L}privacy/").json()["body"] == body
    # terms not touched
    assert client_user.get(f"{L}terms/").json()["updated"] is None


def test_empty_or_huge_text_is_refused(admin):
    r = admin.put(f"{L}terms/", {"body": "   "}, format="json")
    assert r.status_code == 400 and "body" in r.json()["error"]["fields"]
    r = admin.put(f"{L}terms/", {"body": "x" * 50_001}, format="json")
    assert r.status_code == 400
    assert admin.put(f"{L}terms/", {"body": 12}, format="json").status_code == 400
