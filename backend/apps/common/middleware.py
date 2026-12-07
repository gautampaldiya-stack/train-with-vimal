"""Keeps the current request around so activity/audit rows can record who and from where."""
import threading

from . import units

_local = threading.local()


def get_current_request():
    return getattr(_local, "request", None)


def client_source(request) -> str:
    """Maps the X-Client header the app sends to the labels the Activity log shows."""
    if request is None:
        return "System"
    header = (request.headers.get("X-Client") or "").lower()
    return {
        "android": "Android app",
        "ios": "iPhone app",
        "web": "Web",
    }.get(header, "Web")


class RequestContextMiddleware:
    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        _local.request = request
        units.reset()
        response = None
        try:
            response = self.get_response(request)
            return response
        finally:
            from . import reflect

            reflect.client_wrote(request, response)  # a client's own log reaches their coach and other devices
            reflect.flush()  # what this request changed, to the client and the other staff (tracker 80)
            _local.request = None
            units.reset()
