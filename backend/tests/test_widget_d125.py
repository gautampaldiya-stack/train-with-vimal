"""Phone home-screen widgets (D-125): `GET me/widget/` says the same as Home, for today and tomorrow."""
from datetime import date, timedelta

from django.utils import timezone

from apps.accounts.models import User
from apps.gym.models import GymSettings
from apps.nutrition.models import FoodLogEntry, MealDayState, WaterLog


def _w(c):
    r = c.get("/api/v1/me/widget/")
    assert r.status_code == 200, r.content
    return r.json()


def test_widget_matches_home(client_user):
    w, home = _w(client_user), client_user.get("/api/v1/me/home/").json()
    today = timezone.localdate()
    assert [date.fromisoformat(d["date"]) for d in w["days"]] == [today, today + timedelta(days=1)]
    assert w["days"][0]["today"] and not w["days"][1]["today"]
    assert w["first_name"] == "Riya" and w["glass_ml"] == 250 and w["accent"].startswith("#")
    t = w["days"][0]
    strip = next(x for x in home["strip"] if x["today"])
    assert t["workout"]["name"] == strip["name"] and t["workout"]["exercises"] == len(strip["exercises"])
    assert t["workout"]["done"] == strip["done"]
    f = t["food"]
    assert f["has_plan"] and f["kcal_target"] == home["macros_target"]["kcal"]
    assert f["water"] == home["water"]
    nm = home["next_meal"]
    assert (f["next_meal"] or {}).get("id") == (nm or {}).get("id")
    if nm:
        assert f["next_meal"]["foods"] and f["next_meal"]["kcal"] > 0
    for k in ("protein", "carbs", "fat"):
        assert f[k]["left"] is None or f[k]["left"] >= 0
    # tomorrow: the first meal of the day, no check-in row
    tm = w["days"][1]
    assert tm["checkin"] is None
    assert tm["food"]["next_meal"] is None or tm["food"]["next_meal"]["pill"] == "planned"


def test_widget_counts_meals_off_plan_and_water(client_user):
    riya, today = User.objects.get(email="riya@example.com"), timezone.localdate()
    FoodLogEntry.objects.filter(client=riya, date=today).delete()
    MealDayState.objects.filter(client=riya, date=today).delete()
    WaterLog.objects.filter(client=riya, date=today).delete()
    f = _w(client_user)["days"][0]["food"]
    assert f["meals_done"] == 0 and not f["all_logged"] and f["kcal_off_plan"] == 0 and f["kcal_eaten"] == 0
    assert f["water"]["ml"] == 0
    # the Log water popup saves the day's total; the widget shows it
    r = client_user.post("/api/v1/me/food-log/water/", {"total": 1750, "date": today.isoformat()}, format="json")
    assert r.status_code in (200, 201), r.content
    FoodLogEntry.objects.create(client=riya, date=today, meal_name="Other", name="Banana", quantity=1, unit_name="piece", grams=120,
                                kcal=105, protein=1, carbs=27, fat=0, source=FoodLogEntry.Source.OFF_PLAN,
                                logged_at=timezone.now())
    f = _w(client_user)["days"][0]["food"]
    assert f["water"]["ml"] == 1750 and f["kcal_off_plan"] == 105 and f["kcal_eaten"] >= 105


def test_widget_brand_colour_follows_branding(client_user):
    g = GymSettings.load()
    g.accent_color = "#DB2777"
    g.save()
    assert _w(client_user)["accent"] == "#DB2777"


def test_widget_is_client_only(trainer, admin):
    from rest_framework.test import APIClient

    assert trainer.get("/api/v1/me/widget/").status_code == 403
    assert admin.get("/api/v1/me/widget/").status_code == 403
    assert APIClient().get("/api/v1/me/widget/").status_code == 401


def _widget_client(client_user):
    from rest_framework.test import APIClient

    r = client_user.post("/api/v1/me/widget/token/")
    assert r.status_code == 201, r.content
    c = APIClient(HTTP_HOST="localhost")
    c.credentials(HTTP_AUTHORIZATION=f"Widget {r.json()['token']}")
    return c, r.json()["token"]


def test_widget_key_reads_and_logs_water(client_user):
    from apps.accounts.models import WidgetToken

    w, raw = _widget_client(client_user)
    assert not WidgetToken.objects.filter(token_hash=raw).exists()  # only the hash is kept
    assert w.get("/api/v1/me/widget/").json()["first_name"] == "Riya"
    today = timezone.localdate().isoformat()
    h = {"HTTP_IDEMPOTENCY_KEY": "widget-water-0001"}
    r = w.post("/api/v1/me/widget/water/", {"total": 2250, "date": today}, format="json", **h)
    assert r.status_code == 200 and r.json()["ml"] == 2250, r.content
    # the same key again (a retry after a lost answer) is answered once, not saved twice
    client_user.post("/api/v1/me/food-log/water/", {"total": 500, "date": today}, format="json")
    r = w.post("/api/v1/me/widget/water/", {"total": 2250, "date": today}, format="json", **h)
    assert r["Idempotent-Replay"] == "true"
    assert WaterLog.objects.get(client__email="riya@example.com", date=today).ml == 500
    # the widget key reaches only the widget views
    assert w.get("/api/v1/me/home/").status_code == 401
    assert w.post("/api/v1/me/food-log/water/", {"ml": 250}, format="json").status_code == 401


def test_widget_water_rules(client_user):
    w, _ = _widget_client(client_user)
    old = (timezone.localdate() - timedelta(days=3)).isoformat()
    assert w.post("/api/v1/me/widget/water/", {"total": 500, "date": old}, format="json").status_code == 400
    r = w.post("/api/v1/me/widget/water/", {"total": 20000}, format="json")
    assert r.status_code == 400 and "error" in r.json()
    assert w.post("/api/v1/me/widget/water/", {"total": "x"}, format="json").status_code == 400


def test_widget_key_dies_with_the_login(client_user):
    w, _ = _widget_client(client_user)
    assert w.get("/api/v1/me/widget/").status_code == 200
    # a new key for the same login replaces the old one
    w2, _ = _widget_client(client_user)
    assert w.get("/api/v1/me/widget/").status_code == 401 and w2.get("/api/v1/me/widget/").status_code == 200
    assert client_user.post("/api/v1/auth/logout/").status_code in (200, 204)
    r = w2.get("/api/v1/me/widget/")
    assert r.status_code == 401 and r.json()["error"]["code"] == "widget_signed_out"


def test_widget_key_stops_for_a_paused_client(client_user):
    from apps.accounts.models import AccountStatus

    w, _ = _widget_client(client_user)
    User.objects.filter(email="riya@example.com").update(status=AccountStatus.PAUSED)
    assert w.get("/api/v1/me/widget/").status_code == 401
    assert w.get("/api/v1/me/widget/", HTTP_AUTHORIZATION="Widget nope").status_code == 401


def test_only_clients_get_a_widget_key(trainer):
    assert trainer.post("/api/v1/me/widget/token/").status_code == 403


def test_widget_workout_lists_exercises_sets_done_and_last_time(client_user):
    """Big Workout widget (Probid 25 Dec): each exercise with its sets done, the day's sets, last time."""
    from apps.clients.metrics import active_program, program_day_for
    from apps.training.models import SetLog, WorkoutLog

    riya, today = User.objects.get(email="riya@example.com"), timezone.localdate()
    pa = active_program(riya, today)
    pd = None
    for i in range(7):  # a day of this plan with exercises, today or soon
        day = today + timedelta(days=i)
        pd = program_day_for(pa, day)
        if pd and pd.exercises.exists():
            break
    assert pd and pd.exercises.exists()
    WorkoutLog.objects.filter(client=riya, date=day).delete()
    wk = next(x for x in _w(client_user)["days"] if date.fromisoformat(x["date"]) == day)["workout"] if day <= today + timedelta(days=1) else None
    pes = list(pd.exercises.select_related("exercise").order_by("order"))
    if wk:
        assert [e["name"] for e in wk["ex_list"]] == [pe.exercise.name for pe in pes]
        assert wk["sets"] == sum(pe.sets for pe in pes) and wk["sets_done"] == 0
    if day != today:
        return  # the rest only makes sense on a workout day today
    # a finished earlier workout of the same day = last time; today 2 sets of the first exercise done
    WorkoutLog.objects.create(client=riya, program_day=pd, date=today - timedelta(days=7), status=WorkoutLog.Status.COMPLETED,
                              duration_seconds=48 * 60, finished_at=timezone.now() - timedelta(days=7))
    log = WorkoutLog.objects.create(client=riya, program_day=pd, date=today)
    pe = pes[0]
    for n in (1, 2):
        SetLog.objects.create(workout=log, program_exercise=pe, exercise=pe.exercise, set_number=n, reps=8, done=True)
    SetLog.objects.create(workout=log, program_exercise=pe, exercise=pe.exercise, set_number=3, reps=8, done=False)
    wk = _w(client_user)["days"][0]["workout"]
    assert wk["ex_list"][0]["sets_done"] == min(2, pe.sets) and wk["sets_done"] == min(2, pe.sets)
    assert all(e["sets_done"] == 0 for e in wk["ex_list"][1:])
    assert wk["last"] == {"date": (today - timedelta(days=7)).isoformat(), "minutes": 48}


def test_widget_rest_day_shows_the_next_workout(client_user):
    """Rest day (Probid 26 Dec): the big Workout widget shows the next planned workout and its exercises."""
    from apps.activity.widget import _workout
    from apps.clients.metrics import active_program, program_day_for

    riya, today = User.objects.get(email="riya@example.com"), timezone.localdate()
    pa = active_program(riya, today)
    rest = next((today + timedelta(days=i) for i in range(14)
                 if not ((pd := program_day_for(pa, today + timedelta(days=i))) and pd.exercises.exists())), None)
    if rest is None:
        return  # this demo plan has no rest day in two weeks
    nd = next(rest + timedelta(days=i) for i in range(1, 8)
              if (pd := program_day_for(pa, rest + timedelta(days=i))) and pd.exercises.exists())
    w = _workout(riya, rest)
    assert w["ex_list"] == [] and w["next"]["date"] == nd
    npd = program_day_for(pa, nd)
    assert [e["name"] for e in w["next"]["ex_list"]] == [pe.exercise.name for pe in npd.exercises.order_by("order")]
    # a workout day has no "next"
    assert _workout(riya, nd)["next"] is None
