"""The units the person reading the answer sees (client More → Units & preferences, D-105).

Everything is stored in kg, cm and ml. Only the words the server writes for a client (History, My account, check-in
review, pushes) are turned into the client's units here. Staff always read kg / cm / L.

The reader is set per request by the auth class (`SessionJWTAuthentication`) and cleared by
`RequestContextMiddleware`; background jobs that write to one client wrap the work in `viewing(client)`.
"""
from contextlib import contextmanager
from contextvars import ContextVar

LB = 2.20462262  # lb in one kg
INCH = 2.54  # cm in one inch
OZ = 29.5735  # ml in one US fl oz

_DEFAULT = ("kg", "cm", "l")
_units: ContextVar[tuple] = ContextVar("units", default=_DEFAULT)


def of(user):
    """(weight, length, water) units of [user]: a client's own choice, kg / cm / L for staff."""
    if user is None or getattr(user, "role", "client") != "client" or not getattr(user, "is_authenticated", True):
        return _DEFAULT
    return (getattr(user, "unit_weight", "kg") or "kg", getattr(user, "unit_length", "cm") or "cm",
            getattr(user, "unit_water", "l") or "l")


def set_reader(user):
    return _units.set(of(user))


def reset(token=None):
    if token is not None:
        _units.reset(token)
    else:
        _units.set(_DEFAULT)


@contextmanager
def viewing(user):
    tok = _units.set(of(user))
    try:
        yield
    finally:
        _units.reset(tok)


def weight_unit():
    return _units.get()[0]


def length_unit():
    return _units.get()[1]


def water_unit():
    return _units.get()[2]


def _g(v, places=1):
    """12.0 → "12", 12.34 → "12.3"."""
    s = f"{round(float(v), places):.{places}f}"
    return s.rstrip("0").rstrip(".") if "." in s else s


def w_num(kg):
    """kg in the reader's weight unit (a number)."""
    return float(kg) * LB if weight_unit() == "lb" else float(kg)


def w(kg, places=1, unit=True):
    """'61.2 kg' / '135 lb'. [places] is for kg; lb always shows one decimal at most, so a weight typed in lb
    (kept as kg with two decimals) reads back the same."""
    if kg is None:
        return "—"
    s = _g(w_num(kg), 1 if weight_unit() == "lb" else places)
    return f"{s} {weight_unit()}" if unit else s


def w_fixed(kg):
    """'61.0 kg' / '134.5 lb' — always one decimal."""
    return f"{w_num(kg):.1f} {weight_unit()}"


def w_delta(kg):
    """'+1.2 kg', '−0.5 lb'."""
    v = w_num(kg)
    return f"{'−' if v < 0 else '+'}{abs(v):.1f} {weight_unit()}"


def w_volume(kg):
    """Total volume: '12,480 kg' / '27,514 lb'."""
    return f"{round(w_num(kg)):,} {weight_unit()}"


def length(cm, places=1):
    """'82 cm' / '32.3 in'."""
    if cm is None:
        return "—"
    v = float(cm) / INCH if length_unit() == "in" else float(cm)
    return f"{_g(v, places)} {length_unit()}"


def height(cm):
    """'170 cm' / '5 ft 7 in'."""
    if cm is None:
        return "—"
    if length_unit() == "in":
        inches = round(float(cm) / INCH)
        return f"{inches // 12} ft {inches % 12} in"
    return f"{_g(cm)} cm"


def water(ml, places=1):
    """'2.5 L' / '85 fl oz'."""
    if ml is None:
        return "—"
    if water_unit() == "oz":
        return f"{round(float(ml) / OZ)} fl oz"
    return f"{_g(float(ml) / 1000, places)} L"
