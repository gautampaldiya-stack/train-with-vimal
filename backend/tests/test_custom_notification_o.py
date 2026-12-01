"""Tracker O (Probid 1 Dec): Send notification to one client (client profile), to picked clients or to all
(Clients list). A trainer reaches only his own clients."""
from apps.accounts.models import Role, User
from apps.notifications.models import Notification

BODY = {"title": "Gym closed Sunday", "body": "The gym is closed this Sunday. Train at home.", "channels": ["push", "in_app"]}


def _aman():
    return User.objects.get(email="aman@trainwithvimal.com")


def _client_of(trainer):
    return User.objects.filter(role=Role.CLIENT, status="active", client_profile__trainer=trainer).first()


def test_send_to_one_client_and_history(trainer):
    c = _client_of(_aman())
    r = trainer.post(f"/api/v1/clients/{c.id}/notifications/", BODY, format="json")
    assert r.status_code == 201, r.content
    n = Notification.objects.get(recipient=c, event="coach_message")
    assert (n.title, n.in_app, n.data["route"]) == ("Gym closed Sunday", True, "/home")
    rows = trainer.get(f"/api/v1/clients/{c.id}/notifications/").json()
    assert rows[0]["title"] == "Gym closed Sunday" and rows[0]["sent_by"] == _aman().full_name
    assert rows[0]["channels"] == ["push", "in_app"]


def test_validation(trainer):
    c = _client_of(_aman())
    url = f"/api/v1/clients/{c.id}/notifications/"
    assert trainer.post(url, {**BODY, "title": " "}, format="json").status_code == 400
    assert trainer.post(url, {**BODY, "body": "x" * 501}, format="json").status_code == 400
    r = trainer.post(url, {**BODY, "channels": []}, format="json")
    assert r.status_code == 400 and "channels" in r.json()["error"]["fields"]
    assert trainer.post(url, {**BODY, "channels": ["sms"]}, format="json").status_code == 400


def test_trainer_cannot_reach_another_trainers_client(trainer):
    other = User.objects.filter(role=Role.CLIENT, status="active").exclude(client_profile__trainer=_aman()).first()
    assert trainer.post(f"/api/v1/clients/{other.id}/notifications/", BODY, format="json").status_code == 404
    # picked ids of someone else's client are dropped
    r = trainer.post("/api/v1/clients/send-notification/", {**BODY, "clients": [str(other.id)]}, format="json")
    assert r.status_code == 400
    assert not Notification.objects.filter(recipient=other, event="coach_message").exists()


def test_send_to_all_trainer_only_his_and_admin_everyone(admin, trainer):
    aman = _aman()
    mine = set(User.objects.filter(role=Role.CLIENT, status="active", client_profile__trainer=aman,
                                   client_profile__removed_at__isnull=True).values_list("id", flat=True))
    r = trainer.post("/api/v1/clients/send-notification/", {**BODY, "all": True}, format="json")
    assert r.status_code == 201 and r.json()["sent"] == len(mine)
    got = set(Notification.objects.filter(event="coach_message").values_list("recipient_id", flat=True))
    assert got == mine
    page = trainer.get("/api/v1/clients/send-notification/").json()
    assert {c["id"] for c in page["clients"]} == {str(i) for i in mine}
    hist = page["history"]
    assert len(hist) == 1 and hist[0]["count"] == len(mine)
    everyone = User.objects.filter(role=Role.CLIENT, status="active", client_profile__removed_at__isnull=True).count()
    r = admin.post("/api/v1/clients/send-notification/", {**BODY, "all": True, "channels": ["in_app"]}, format="json")
    assert r.json()["sent"] == everyone


def test_send_to_picked(admin):
    picked = list(User.objects.filter(role=Role.CLIENT, status="active")[:2])
    r = admin.post("/api/v1/clients/send-notification/", {**BODY, "clients": [str(u.id) for u in picked]},
                   format="json")
    assert r.json()["sent"] == 2
    row = admin.get("/api/v1/clients/send-notification/").json()["history"][0]
    assert row["count"] == 2 and row["title"] == BODY["title"]
