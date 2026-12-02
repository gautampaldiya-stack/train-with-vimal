"""One-page automation (Probid 2 Dec, D-104): when / who / title + message / channels / send again, no step list.
Old step automations keep working as they were."""
from datetime import timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.automations import engine
from apps.automations.models import Automation, AutomationRun
from apps.notifications.models import Delivery, Notification

URL = "/api/v1/automations/"


def _body(**kw):
    b = {"name": "Sunday nudge", "simple": True, "trigger": "every_week", "trigger_config": {"weekday": 6, "time": "18:30"},
         "title": "Hi {{first_name}}, plan your week", "body": "Coach {{coach_name}} has your plan ready.",
         "channels": ["email", "push"], "resend_days": 2, "audience": "all"}
    b.update(kw)
    return b


def test_simple_automation_saves_and_turns_on(admin):
    r = admin.post(URL, _body(), format="json")
    assert r.status_code == 201, r.content
    a = r.json()
    assert a["simple"] is True and a["channels"] == ["push", "email"]  # fixed order
    assert [s["kind"] for s in a["steps"]] == ["message", "wait", "message"]  # list chips
    assert a["steps"][0]["summary"] == "Send “Hi {{first_name}}, plan your week” by Push and Email"
    assert a["stop_on_response"] is True and a["trigger_line"] == "Every Sunday at 6:30 pm"
    assert admin.post(URL + f"{a['id']}/turn-on/").json()["status"] == "on"
    # a run's steps are made from the message: send, wait 2 days, send again
    steps = engine.steps_of(Automation.objects.get(id=a["id"]))
    assert [s.kind for s in steps] == ["message", "wait", "message"] and steps[1].config == {"days": 2}


def test_simple_turn_on_says_what_is_missing(admin):
    a = admin.post(URL, _body(title="", channels=[], audience="pick"), format="json").json()
    r = admin.post(URL + f"{a['id']}/turn-on/")
    assert r.status_code == 400
    probs = r.json()["error"]["fields"]["problems"]
    assert probs == ["Write the title.", "Pick at least one channel.", "Pick at least one client."]


def test_simple_rules(admin, client_user):
    riya = User.objects.get(email="riya@example.com")
    for bad in ({"channels": ["whatsapp"]}, {"resend_days": 31}, {"body": "x" * 1001},
                {"audience_clients": [str(User.objects.get(email="aman@trainwithvimal.com").id)]}):
        r = admin.post(URL, _body(**bad), format="json")
        assert r.status_code == 400, (bad, r.content)
    a = admin.post(URL, _body(), format="json").json()
    assert admin.patch(URL + f"{a['id']}/", {"simple": False}, format="json").status_code == 400
    assert client_user.post(URL, _body(), format="json").status_code == 403
    # picked clients: only they get it, and the list shows them
    r = admin.patch(URL + f"{a['id']}/", {"audience": "pick", "audience_clients": [str(riya.id)]}, format="json")
    assert r.status_code == 200, r.content
    assert [c["full_name"] for c in r.json()["audience_clients_detail"]] == [riya.full_name]
    auto = Automation.objects.get(id=a["id"])
    karan = User.objects.filter(role="client", status="active", client_profile__removed_at__isnull=True) \
        .exclude(id=riya.id).first()
    assert engine.applies_to(auto, riya) and not engine.applies_to(auto, karan)
    # back to all clients clears the pick
    r = admin.patch(URL + f"{a['id']}/", {"audience": "all"}, format="json")
    assert r.json()["audience_clients_detail"] == [] and engine.applies_to(Automation.objects.get(id=a["id"]), karan)


def test_trainer_sees_only_own_clients_to_pick(trainer):
    other = User.objects.filter(role="client").exclude(client_profile__trainer__email="aman@trainwithvimal.com").first()
    if other is None:
        return
    r = trainer.post(URL, _body(audience="pick", audience_clients=[str(other.id)]), format="json")
    assert r.status_code in (400, 403), r.content


def test_run_sends_the_message_then_again_unless_the_client_responds(admin, django_capture_on_commit_callbacks):
    riya = User.objects.get(email="riya@example.com")
    a = admin.post(URL, _body(trigger="client_approved", trigger_config={}, channels=["in_app", "email"]),
                   format="json").json()
    admin.post(URL + f"{a['id']}/turn-on/")
    auto = Automation.objects.get(id=a["id"])
    with django_capture_on_commit_callbacks(execute=True):
        run = engine.start_run(auto, riya, "test")  # the queued task runs the first step after commit
    run.refresh_from_db()
    assert run.status == "waiting" and run.step_index == 2  # sent, then parked on the wait
    n = Notification.objects.filter(recipient=riya, event="automation").latest("created_at")
    coach = riya.client_profile.trainer.full_name
    assert n.title == "Hi Riya, plan your week" and n.body == f"Coach {coach} has your plan ready." and n.in_app
    assert Delivery.objects.filter(notification=n, channel="email", automation_run=run).exists()
    # after 2 days it goes again
    AutomationRun.objects.filter(id=run.id).update(next_run_at=timezone.now() - timedelta(minutes=1))
    engine.process_due_runs()
    run.refresh_from_db()
    assert run.status == "finished" and Notification.objects.filter(recipient=riya, event="automation").count() == 2
    # a second run stops when the client responds
    run2 = engine.advance(engine.start_run(auto, riya, "test-2"))
    engine.response_received(riya)
    run2.refresh_from_db()
    assert run2.status == "stopped"


def test_old_step_automations_still_run(admin):
    a = Automation.objects.get(name="Client onboarding")
    assert a.simple is False and len(engine.steps_of(a)) == a.steps.count() > 0
