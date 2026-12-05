"""Gautam 2026-10-23: the admin can give one trainer Automations and Assign clients; the "What clients see" and
access saves use PUT; the gym profile has social links."""
from apps.accounts.models import User
from apps.trainers.models import AccessMode


def _grant(email, **perms):
    tp = User.objects.get(email=email).trainer_profile
    tp.access_mode = AccessMode.CUSTOM
    tp.permissions = {**tp.effective_permissions(), **perms}
    tp.save()
    return tp


def test_admin_saves_trainer_visibility_and_access_with_put(admin):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    vis = admin.get(f"/api/v1/trainers/{aman.id}/visibility/").json()["visibility"]
    key = next(iter(vis))
    r = admin.put(f"/api/v1/trainers/{aman.id}/visibility/", {key: not vis[key]}, format="json")
    assert r.status_code == 200, r.content
    assert r.json()["visibility"][key] is (not vis[key])
    r = admin.put(f"/api/v1/trainers/{aman.id}/access/", {"access_mode": "custom", "permissions": {"automations.manage": True}},
                  format="json")
    assert r.status_code == 200, r.content
    # a plain PUT on the trainer itself is still not allowed (PATCH edits it)
    assert admin.put(f"/api/v1/trainers/{aman.id}/", {}, format="json").status_code == 405


def test_automations_need_the_permission(trainer):
    assert trainer.get("/api/v1/automations/").status_code == 403
    me = trainer.get("/api/v1/auth/me/").json()
    assert me["permissions"]["automations.manage"] is False
    _grant("aman@trainwithvimal.com", **{"automations.manage": True})
    assert trainer.get("/api/v1/automations/").status_code == 200
    assert trainer.get("/api/v1/message-templates/").status_code == 200


def test_assign_clients_permission_lets_a_trainer_change_the_trainer(trainer):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    client = User.objects.filter(client_profile__trainer=aman).first()
    url = f"/api/v1/clients/{client.id}/trainers/"
    assert trainer.get(url).status_code == 403
    _grant("aman@trainwithvimal.com", **{"clients.assign": True})
    assert trainer.get(url).status_code == 200


def test_gym_social_links(admin):
    r = admin.patch("/api/v1/settings/gym/", {"youtube": "youtube.com/@twv", "facebook": "facebook.com/twv"}, format="json")
    assert r.status_code == 200 and r.json()["youtube"] == "youtube.com/@twv" and r.json()["profile_saved_at"]
    pub = admin.get("/api/v1/gym/").json()
    assert pub["facebook"] == "facebook.com/twv"


def test_from_address_part_before_at(admin):
    from apps.gym.models import Integration

    url = "/api/v1/settings/integrations/email_domain/"
    assert admin.post(url + "save/", {"config": {"domain": "prowavetech.in", "local": "Bad Name"}},
                      format="json").status_code == 400
    r = admin.post(url + "save/", {"config": {"domain": "prowavetech.in", "local": "coach"}}, format="json")
    assert r.status_code == 200, r.content
    integ = Integration.objects.get(kind="email_domain")
    integ.status = Integration.Status.CONNECTED
    integ.save()
    assert Integration.from_email() == "coach@prowavetech.in"


def test_packages_show_again(admin):
    """Packages are back (Probid 3 Dec): package triggers, the Renewal starter and its message show."""
    rows = admin.get("/api/v1/automations/").json()
    rows = rows.get("results", rows) if isinstance(rows, dict) else rows
    assert any(a["trigger"] == "package_ending" for a in rows)
    cat = admin.get("/api/v1/automations/catalog/").json()
    assert {"package_starts", "package_ending"} <= {t["key"] for t in cat["triggers"]}
    assert any(s["trigger"] == "package_ending" for s in cat["starters"])
    tpls = admin.get("/api/v1/message-templates/").json()
    tpls = tpls.get("results", tpls) if isinstance(tpls, dict) else tpls
    assert any(t["group"] == "packages" for t in tpls)
