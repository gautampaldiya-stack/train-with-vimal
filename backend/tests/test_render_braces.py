"""Probid 14 Dec 2026: an automation typed as "hello{{first_name} ..." reached the client as raw text."""
from apps.notifications.rendering import render


def test_one_or_two_braces_fill_known_variables():
    ctx = {"first_name": "Riya", "gym_name": "Train With Vimal"}
    assert render("hello{{first_name} this is demo", ctx) == "helloRiya this is demo"
    assert render("Hi {{ first_name }}, {first_name}, {{First_Name}}", ctx) == "Hi Riya, Riya, Riya"
    assert render("{{gym_name}}", ctx) == "Train With Vimal"


def test_unknown_names_and_plain_braces_stay():
    ctx = {"first_name": "Riya"}
    assert render("{{shoe_size}} and {not a var} and {}", ctx) == "{{shoe_size}} and {not a var} and {}"
