"""Tracker 78 (Probid 1 Dec, D-94): every trainer and Vimal (the app's link) has a main invite link: made when the
trainer is added (never on a read), no end date, no limit, sign-ups wait in Approvals. Vimal may delete any link,
main ones too; a trainer can't delete his main link. Vimal's link brings sign-ups with no coach
(Vimal picks one in Approvals). When a trainer leaves and all his clients go to another trainer, his links go too."""
from rest_framework.test import APIClient

from apps.accounts.models import Role, User
from apps.clients.models import Approval, InviteLink

BODY = {"full_name": "Link Person", "email": "lp@example.com", "phone": "+919800011199", "password": "Kx9!rLm2qT",
        "accept_terms": True, "platform": "web"}


def test_every_trainer_and_vimal_has_a_main_link(admin, trainer):
    rows = admin.get("/api/v1/invite-links/").json()
    staff = User.objects.filter(role__in=[Role.ADMIN, Role.TRAINER], status="active")
    mains = {r["trainer"]["id"] for r in rows if r["is_main"]}
    assert mains == {str(u.id) for u in staff}
    m = next(r for r in rows if r["is_main"])
    assert m["expires_at"] is None and m["max_uses"] is None and m["needs_approval"] is True
    # a trainer sees his own, first
    mine = trainer.get("/api/v1/invite-links/").json()
    aman = User.objects.get(email="aman@trainwithvimal.com")
    assert mine[0]["is_main"] and mine[0]["trainer"]["id"] == str(aman.id)
    assert trainer.get("/api/v1/invite-links/mine/").json()["id"] == mine[0]["id"]


def test_main_link_cannot_be_made_to_end(admin):
    rows = admin.get("/api/v1/invite-links/").json()
    m = next(r for r in rows if r["is_main"])
    r = admin.patch(f"/api/v1/invite-links/{m['id']}/", {"max_uses": 5, "needs_approval": False, "label": "Main"},
                    format="json")
    assert r.status_code == 200
    link = InviteLink.objects.get(id=m["id"])
    assert (link.max_uses, link.needs_approval, link.label) == (None, True, "Main")


def test_vimal_deletes_a_main_link_and_it_is_not_made_again(admin, trainer):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    m = InviteLink.objects.get(trainer=aman, is_main=True)
    # a trainer can't delete his own main link
    assert trainer.delete(f"/api/v1/invite-links/{m.id}/").status_code == 400
    assert admin.delete(f"/api/v1/invite-links/{m.id}/").status_code == 204
    # reading the lists does not bring it back
    admin.get("/api/v1/invite-links/")
    trainer.get("/api/v1/invite-links/")
    assert trainer.get("/api/v1/invite-links/mine/").status_code == 204
    assert not InviteLink.objects.filter(trainer=aman, is_main=True).exists()
    # Undo brings it back
    assert admin.post(f"/api/v1/invite-links/{m.id}/restore/").status_code == 200
    assert InviteLink.objects.filter(trainer=aman, is_main=True).count() == 1


def test_vimals_link_brings_a_signup_with_no_coach(admin):
    vimal = User.objects.get(role=Role.ADMIN)
    code = admin.get("/api/v1/invite-links/mine/").json()["code"]
    assert InviteLink.objects.get(code=code).trainer == vimal
    r = APIClient(HTTP_HOST="localhost").post(f"/api/v1/join/{code}/", BODY, format="json")
    assert r.status_code in (200, 201), r.content
    u = User.objects.get(email="lp@example.com")
    assert u.client_profile.trainer is None and u.status == "pending"
    assert Approval.objects.filter(client=u).exists()


def test_links_follow_the_clients_when_a_trainer_leaves(admin):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    other = User.objects.filter(role=Role.TRAINER, status="active").exclude(id=aman.id).first()
    admin.get("/api/v1/invite-links/")  # main links exist
    other.trainer_profile.max_clients = 500
    other.trainer_profile.save()
    codes = list(InviteLink.objects.filter(trainer=aman).values_list("code", flat=True))
    r = admin.post(f"/api/v1/trainers/{aman.id}/deactivate/", {"move_to": str(other.id)}, format="json")
    assert r.status_code == 200, r.content
    moved = InviteLink.objects.filter(code__in=codes)
    assert codes and all(link.trainer_id == other.id and not link.is_main for link in moved)
    assert InviteLink.objects.filter(trainer=other, is_main=True).count() == 1
    # the link Aman shared still works and brings the new coach
    page = APIClient(HTTP_HOST="localhost").get(f"/api/v1/join/{codes[0]}/").json()
    assert page["state"] == "on" and page["trainer"]["full_name"] == other.full_name


def test_new_trainer_gets_a_main_link(admin):
    r = admin.post("/api/v1/trainers/", {"full_name": "Neha Singh", "email": "neha.t@example.com",
                                         "phone": "+919811100022", "send_invite": False}, format="json")
    assert r.status_code == 201, r.content
    assert InviteLink.objects.filter(trainer__email="neha.t@example.com", is_main=True).count() == 1
