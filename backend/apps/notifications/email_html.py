"""The HTML look of every email (Probid 30 Nov: "notification and mail ache design and msg ke sath jae").

Before, emails went out as plain text only. Now each one also has a simple branded HTML part: the gym logo and name,
the subject as a heading, the text in short paragraphs, one blue button that opens the right page of the app, and a
small footer saying where to change emails. Plain text stays as the fallback part. Inline styles only (mail apps drop
<style>), table layout, 560px wide, readable on a phone. Text is escaped, so nothing an admin types can add markup.
"""
from html import escape

from django.conf import settings

ACCENT = "#2563EB"  # --accent in design/screens/twv.css
INK = "#0F172A"
MUTED = "#64748B"
LINE = "#E2E8F0"
BG = "#F5F7FB"


def app_link(route):
    """Full https link to a page of the web app, or "" (no button) when the route or site is unknown."""
    base = (settings.FRONTEND_URL or "").rstrip("/")
    if not route or not str(route).startswith("/") or not base.startswith("http"):
        return ""
    return base + str(route)


def _paragraphs(body):
    out = []
    for block in (body or "").strip().split("\n\n"):
        if block.strip():
            text = "<br>".join(escape(line) for line in block.strip().splitlines())
            out.append(f'<p style="margin:0 0 14px;font-size:15px;line-height:1.6;color:{INK}">{text}</p>')
    return "".join(out)


def _url(v):
    v = (v or "").strip()
    if not v:
        return ""
    return v if v.startswith("http") else "https://" + v.lstrip("/")


def _on_brand(hex_):
    """White text on the brand colour, near black on a very light one."""
    try:
        r, g, b = (int(hex_.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
    except ValueError:
        return "#ffffff"
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    return INK if lum > 0.62 else "#ffffff"


def _gym():
    """Name, brand colour, contact and links from Settings, plus Vimal's name and photo for the coach lines."""
    try:
        from apps.accounts.models import User
        from apps.gym.models import GymSettings

        from .images import url

        g = GymSettings.load()
        admin = User.objects.filter(role="admin", is_active=True).order_by("date_joined").first()
        photo = url(admin.avatar.name) if admin is not None and admin.avatar else ""
        return {"name": g.name, "accent": g.accent_color or ACCENT, "address": g.address, "phone": g.phone,
                "instagram": g.instagram, "youtube": g.youtube, "website": g.website,
                "coach": admin.first_name if admin else "", "coach_initials": admin.initials if admin else "",
                "coach_photo": photo if photo.startswith("https://") else "", "coach_role": g.coach_role}
    except Exception:  # no database (e.g. a unit test without db): the plain look
        return {"name": "", "accent": ACCENT, "address": "", "phone": "", "instagram": "", "youtube": "",
                "website": "", "coach": "", "coach_initials": "", "coach_photo": "", "coach_role": ""}


def render_email(subject, body, *, link="", button="Open in the app", gym=None, image=""):
    """The Train With Vimal email (Probid 12 Dec 2026: "acha but simple", "jese gym coach se msg aata hai", "image
    daal sakte hain"). It reads like a note from the coach: logo and gym name on top; a white card with a thin top
    line in the gym's brand colour (Settings -> Branding, so it follows any change); Coach Vimal's photo and name;
    the subject, an optional picture, the text, one button in the brand colour and "Stay strong, Vimal"; links,
    address and phone under it. The Emails & alerts preview draws the same."""
    info = _gym()
    gym = escape(gym or info["name"] or settings.APP_NAME or "Train With Vimal")
    accent = info["accent"] if str(info["accent"]).startswith("#") and len(info["accent"]) == 7 else ACCENT
    on = _on_brand(accent)
    base = (settings.FRONTEND_URL or "").rstrip("/")
    logo = (f'<img src="{escape(base)}/icons/Icon-192.png" width="30" height="30" alt="" '
            f'style="display:block;border-radius:50%;border:0">') if base.startswith("https://") else ""
    coach = escape(info["coach"])
    if info["coach_photo"]:
        face = (f'<img src="{escape(info["coach_photo"])}" width="44" height="44" alt="" '
                f'style="display:block;border-radius:50%;border:0;object-fit:cover">')
    else:
        face = (f'<div style="width:44px;height:44px;border-radius:50%;background:{accent};color:{on};font-size:15px;'
                f'font-weight:800;line-height:44px;text-align:center">{escape(info["coach_initials"] or "TV")}</div>')
    head = (f'<table role="presentation" cellpadding="0" cellspacing="0" style="margin:0 0 22px"><tr>'
            f'<td style="padding-right:12px;vertical-align:middle">{face}</td>'
            f'<td style="vertical-align:middle"><div style="font-size:15px;font-weight:700;color:{INK}">Coach {coach}</div>'
            f'<div style="font-size:13px;color:{MUTED}">{escape(info["coach_role"] or "")}{" · " if info["coach_role"] else ""}{gym}</div>'
            f'</td></tr></table>') if coach else ""
    pic = (f'<img src="{escape(image)}" width="100%" alt="" style="display:block;width:100%;max-width:480px;height:auto;'
           f'border-radius:12px;border:0;margin:0 0 18px">') if str(image).startswith("http") else ""
    cta = (f'<table role="presentation" cellpadding="0" cellspacing="0" style="margin:10px 0 4px"><tr>'
           f'<td style="border-radius:10px;background:{accent}">'
           f'<a href="{escape(link)}" style="display:inline-block;padding:13px 24px;font-size:15px;font-weight:700;'
           f'color:{on};text-decoration:none;border-radius:10px">{escape(button)}</a></td></tr></table>') if link else ""
    sign = (f'<p style="margin:22px 0 0;font-size:15px;line-height:1.5;color:{INK}">Stay strong,<br>'
            f'<strong>{coach}</strong></p>') if coach else ""
    links = [(lbl, _url(info[k])) for k, lbl in (("instagram", "Instagram"), ("youtube", "YouTube"),
                                                   ("website", "Website")) if info[k]]
    link_row = " &middot; ".join(f'<a href="{escape(u)}" style="color:{accent};text-decoration:none;font-weight:600">'
                                 f'{lbl}</a>' for lbl, u in links)
    contact = " &middot; ".join(escape(x) for x in (info["address"], info["phone"]) if x)
    return f"""<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{escape(subject)}</title></head>
<body style="margin:0;padding:0;background:{BG};font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:{BG}"><tr><td align="center" style="padding:30px 14px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:540px">
<tr><td align="center" style="padding:0 0 16px"><table role="presentation" cellpadding="0" cellspacing="0"><tr>
{f'<td style="padding-right:8px;vertical-align:middle">{logo}</td>' if logo else ''}
<td style="vertical-align:middle;font-size:15px;font-weight:800;color:{INK}">{gym}</td></tr></table></td></tr>
<tr><td style="background:#ffffff;border:1px solid {LINE};border-top:4px solid {accent};border-radius:14px;padding:28px 30px 28px">
{head}
<h1 style="margin:0 0 16px;font-size:21px;line-height:1.35;font-weight:800;color:{INK}">{escape(subject)}</h1>
{pic}{_paragraphs(body)}{cta}{sign}
</td></tr>
<tr><td align="center" style="padding:20px 10px 0;font-size:12px;line-height:1.7;color:{MUTED}">
{f'<div>{link_row}</div>' if link_row else ''}{f'<div>{contact}</div>' if contact else ''}
<div>You get this email from {gym}. You can change which emails you get in the app's notification settings.</div>
{f'<div>Button not working? Open <a href="{escape(link)}" style="color:{accent};word-break:break-all">{escape(link)}</a></div>' if link else ''}
</td></tr></table>
</td></tr></table>
</body></html>"""
