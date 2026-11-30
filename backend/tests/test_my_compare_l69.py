"""Tracker L69/L70: the client compares two weeks (same numbers as the coach's Compare)."""
from datetime import timedelta

from django.utils import timezone


def test_client_compares_two_weeks(client_user, trainer):
    t = timezone.localdate()
    mon = t - timedelta(days=t.weekday())
    q = {"a_from": mon - timedelta(days=7), "a_to": mon - timedelta(days=1), "b_from": mon, "b_to": mon + timedelta(days=6)}
    r = client_user.get("/api/v1/me/compare/", q)
    assert r.status_code == 200, r.content
    d = r.json()
    for side in ("a", "b"):
        assert {"workouts", "meals", "checkins", "habits", "body"} <= set(d[side])
        assert "best" in d[side]["workouts"]
    assert client_user.get("/api/v1/me/compare/", {"a_from": "x"}).status_code == 400
    assert trainer.get("/api/v1/me/compare/", q).status_code == 403
