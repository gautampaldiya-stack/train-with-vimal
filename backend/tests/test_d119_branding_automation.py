"""D-119 (Probid / Vimal 12 Dec 2026): branding reaches every open app, the gym's default theme is used by
everyone who never picked their own, automation times to the minute, {{gym_name}} is the gym's name, and a
one-page automation can go to trainers too (schedule triggers only)."""
from datetime import datetime

from django.utils import timezone

from apps.accounts.models import User
from apps.automations import engine
from apps.automations.models import Automation
from apps.gym.models import GymSettings
from apps.notifications.models import Notification
from apps.notifications.rendering import context_for

URL = "/api/v1/automations/"


def _body(**kw):
    b = {"name": "Gym closed", "simple": True, "trigger": "on_date",
         "trigger_config": {"date": "2026-12-20", "time": "10:35"},
         "title": "Hi {{first_name}}", "body": "{{gym_name}} is closed on Sunday.", "channels": ["in_app"],
         "audience": "everyone"}
    b.update(kw)
    return b


# ---------------------------------------------------------------- theme
def test_default_theme_reaches_everyone_who_did_not_pick(admin, trainer, client_user):
    admin.patch("/api/v1/settings/branding/", {"theme": "dark"}, format="json")
    assert client_user.get("/api/v1/auth/me/").json()["theme"] == "light"  # a draft is not live
    admin.post("/api/v1/settings/branding/apply/")
    for who in (admin, trainer, client_user):
        assert who.get("/api/v1/auth/me/").json()["theme"] == "dark"
    # the client picks Light: it is theirs now, a later default does not change it
    assert client_user.patch("/api/v1/auth/me/", {"theme": "light"}, format="json").json()["theme"] == "light"
    admin.patch("/api/v1/settings/branding/", {"theme": "system"}, format="json")
    admin.post("/api/v1/settings/branding/apply/")
    assert client_user.get("/api/v1/auth/me/").json()["theme"] == "light"
    assert trainer.get("/api/v1/auth/me/").json()["theme"] == "system"
    admin.post("/api/v1/settings/branding/reset/")
    assert trainer.get("/api/v1/auth/me/").json()["theme"] == "light"


def test_apply_and_reset_tell_every_open_app(admin, monkeypatch, django_capture_on_commit_callbacks):
    sent = []
    monkeypatch.setattr("apps.notifications.realtime.send_to_everyone", lambda e, p: sent.append((e, p)))
    admin.patch("/api/v1/settings/branding/", {"accent_color": "#E11D48"}, format="json")
    assert sent == []
    with django_capture_on_commit_callbacks(execute=True):
        admin.post("/api/v1/settings/branding/apply/")
    with django_capture_on_commit_callbacks(execute=True):
        admin.post("/api/v1/settings/branding/reset/")
    assert sent == [("branding", {"accent_color": "#E11D48", "theme": "light"}),
                    ("branding", {"accent_color": "#2563EB", "theme": "light"})]


# ---------------------------------------------------------------- time, gym name
def test_any_minute_sends_within_five_minutes(admin):
    a = admin.post(URL, _body(audience="all"), format="json").json()
    assert admin.post(URL + f"{a['id']}/turn-on/").json()["status"] == "on"
    auto = Automation.objects.get(id=a["id"])
    assert auto.trigger_config["time"] == "10:35"
    tz = timezone.get_current_timezone()

    def at(h, m):
        return list(engine.candidates(auto, timezone.make_aware(datetime(2026, 12, 20, h, m), tz)))

    assert at(10, 30) == [] and at(11, 35) == []
    assert at(10, 35) and at(10, 39)
    assert at(10, 40)  # D-121: a late poll in the hour still sends (the run's key keeps it to once)


def test_gym_name_is_the_gym_profile_name(db):
    g = GymSettings.load()
    g.name = "Vimal Fitness Studio"
    g.save()
    riya = User.objects.get(email="riya@example.com")
    assert context_for(riya)["gym_name"] == "Vimal Fitness Studio"


# ---------------------------------------------------------------- trainers as recipients
def test_clients_and_trainers_both_get_a_schedule_message(admin):
    a = admin.post(URL, _body(), format="json").json()
    assert admin.post(URL + f"{a['id']}/turn-on/").json()["status"] == "on"
    auto = Automation.objects.get(id=a["id"])
    now = timezone.make_aware(datetime(2026, 12, 20, 10, 36), timezone.get_current_timezone())
    people = [u for u, _ in engine.candidates(auto, now) if engine.applies_to(auto, u)]
    roles = {u.role for u in people}
    assert roles == {"client", "trainer", "admin"}  # Vimal coaches too
    # all trainers only
    admin.patch(URL + f"{a['id']}/", {"audience": "trainers"}, format="json")
    auto.refresh_from_db()
    people = [u for u, _ in engine.candidates(auto, now) if engine.applies_to(auto, u)]
    assert people and {u.role for u in people} == {"trainer", "admin"}


def test_run_sends_to_a_trainer_with_their_own_name(admin, django_capture_on_commit_callbacks):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    a = admin.post(URL, _body(audience="pick", audience_clients=[str(aman.id)], resend_days=2,
                              title="Hi {{first_name}}", body="Coach {{coach_name}}"), format="json").json()
    admin.post(URL + f"{a['id']}/turn-on/")
    auto = Automation.objects.get(id=a["id"])
    assert engine.applies_to(auto, aman)
    with django_capture_on_commit_callbacks(execute=True):
        run = engine.start_run(auto, aman, "date:test")
    run.refresh_from_db()
    n = Notification.objects.filter(recipient=aman, event="automation").latest("created_at")
    assert n.title == f"Hi {aman.first_name}" and n.body == f"Coach {aman.full_name}"
    # the "send again" is for clients only
    run.step_index = 2
    engine.run_step(run, engine.steps_of(auto)[2])
    assert Notification.objects.filter(recipient=aman, event="automation").count() == 1


def test_trainers_only_on_schedule_triggers(admin):
    a = admin.post(URL, _body(trigger="client_approved", trigger_config={}), format="json").json()
    r = admin.post(URL + f"{a['id']}/turn-on/")
    assert r.status_code == 400
    assert any("Trainers get it only" in p for p in r.json()["error"]["fields"]["problems"])
    auto = Automation.objects.get(id=a["id"])
    assert not engine.applies_to(auto, User.objects.get(email="aman@trainwithvimal.com"))


def test_only_the_admin_sends_to_trainers(trainer):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    for body in (_body(), _body(audience="trainers"), _body(audience="pick", audience_clients=[str(aman.id)])):
        r = trainer.post(URL, body, format="json")
        assert r.status_code in (400, 403), r.content


def test_picked_trainer_shows_with_role(admin):
    aman = User.objects.get(email="aman@trainwithvimal.com")
    riya = User.objects.get(email="riya@example.com")
    r = admin.post(URL, _body(audience="pick", audience_clients=[str(aman.id), str(riya.id)]), format="json")
    assert r.status_code == 201, r.content
    assert {(p["full_name"], p["role"]) for p in r.json()["audience_clients_detail"]} == {
        (aman.full_name, "trainer"), (riya.full_name, "client")}


# ---------------------------------------------------------------- branded email
def test_email_uses_the_gym_brand_and_sign_off(db):
    from apps.notifications.email_html import render_email

    g = GymSettings.load()
    g.accent_color, g.name, g.instagram = "#DB2777", "Train With Vimal", "instagram.com/trainwithvimal"
    g.save()
    html = render_email("Hi Riya <b>", "Line one\n\nLine two", link="https://twv.example/x")
    assert "background:#DB2777" in html  # the button: brand colour
    assert "border-top" not in html  # Probid: no coloured top border
    assert "Online" not in html  # the About page line "Head coach · Online" signs as "Head coach"
    assert "Button not working" not in html
    assert "Train With Vimal" in html and "Instagram" in html
    assert "<b>" not in html and "&lt;b&gt;" in html  # what an admin types is escaped
    # a very light brand colour gets dark text
    g.accent_color = "#FDE68A"
    g.save()
    assert "color:#0F172A" in render_email("x", "y", link="https://twv.example/x")


def _png():
    import io

    from django.core.files.uploadedfile import SimpleUploadedFile
    from PIL import Image

    buf = io.BytesIO()
    Image.new("RGB", (40, 20), (219, 39, 119)).save(buf, "PNG")
    return SimpleUploadedFile("banner.png", buf.getvalue(), content_type="image/png")


def test_message_picture_upload_and_use(admin, trainer, client_user):
    from apps.notifications.models import MessageTemplate

    assert client_user.post("/api/v1/message-images/", {"image": _png()}, format="multipart").status_code == 403
    bad = admin.post("/api/v1/message-images/", {"image": _png().__class__("x.png", b"not a picture")},
                     format="multipart")
    assert bad.status_code == 400 and "image" in bad.json()["error"]["fields"]
    r = admin.post("/api/v1/message-images/", {"image": _png()}, format="multipart")
    assert r.status_code == 201, r.content
    path = r.json()["path"]
    assert path.startswith("message-images/") and r.json()["url"]
    t = MessageTemplate.objects.filter(group="coaching").first()
    r = admin.patch(f"/api/v1/message-templates/{t.id}/", {"image": path}, format="json")
    assert r.status_code == 200 and r.json()["image"] == path and r.json()["image_url"]
    # only an uploaded picture: no other server file
    for bad in ("../settings.py", "avatars/x.png", "message-images/missing.png"):
        assert admin.patch(f"/api/v1/message-templates/{t.id}/", {"image": bad}, format="json").status_code == 400
    # one-page automation keeps it, and its run puts it on the message
    a = admin.post(URL, _body(audience="all", image=path), format="json")
    assert a.status_code == 201 and a.json()["image"] == path
    steps = engine.steps_of(Automation.objects.get(id=a.json()["id"]))
    assert steps[0].config["image"] == path


def test_email_shows_the_picture(db, settings):
    from apps.notifications.email_html import render_email

    html = render_email("Hi", "Text", image="https://twv.example/media/message-images/a.png")
    assert '<img src="https://twv.example/media/message-images/a.png"' in html
    assert "message-images" not in render_email("Hi", "Text", image="javascript:alert(1)")
