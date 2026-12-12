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
    """Name, brand colour, tagline, contact and links from Settings, plus Vimal's first name for the sign-off."""
    try:
        from apps.accounts.models import User
        from apps.gym.models import GymSettings

        g = GymSettings.load()
        admin = User.objects.filter(role="admin", is_active=True).order_by("date_joined").first()
        return {"name": g.name, "accent": g.accent_color or ACCENT, "tagline": g.tagline, "address": g.address,
                "phone": g.phone, "instagram": g.instagram, "youtube": g.youtube, "website": g.website,
                "coach": admin.first_name if admin else ""}
    except Exception:  # no database (e.g. a unit test without db): the plain look
        return {"name": "", "accent": ACCENT, "tagline": "", "address": "", "phone": "", "instagram": "",
                "youtube": "", "website": "", "coach": ""}


def render_email(subject, body, *, link="", button="Open in the app", gym=None):
    """The Train With Vimal email (Probid 12 Dec 2026: "acha Train With Vimal ka template"): a header band in the
    gym's brand colour with the logo, name and tagline; the subject as a heading, the text, one button; a sign-off
    from the coach; and a footer with the address and links. The Emails & alerts preview draws the same."""
    info = _gym()
    gym = escape(gym or info["name"] or settings.APP_NAME or "Train With Vimal")
    accent = info["accent"] if str(info["accent"]).startswith("#") and len(info["accent"]) == 7 else ACCENT
    on = _on_brand(accent)
    base = (settings.FRONTEND_URL or "").rstrip("/")
    logo = (f'<img src="{escape(base)}/icons/Icon-192.png" width="40" height="40" alt="" '
            f'style="display:block;border-radius:10px;border:0;background:#ffffff">') if base.startswith("https://") else (
        f'<div style="width:40px;height:40px;border-radius:10px;background:#ffffff;color:{accent};font-size:14px;'
        f'font-weight:800;line-height:40px;text-align:center">TWV</div>')
    tagline = (f'<div style="font-size:12.5px;line-height:1.4;color:{on};opacity:.85;margin-top:2px">'
               f'{escape(info["tagline"])}</div>') if info["tagline"] else ""
    cta = (f'<table role="presentation" cellpadding="0" cellspacing="0" style="margin:10px 0 4px"><tr>'
           f'<td style="border-radius:10px;background:{accent}">'
           f'<a href="{escape(link)}" style="display:inline-block;padding:13px 24px;font-size:15px;font-weight:700;'
           f'color:{on};text-decoration:none;border-radius:10px">{escape(button)}</a></td></tr></table>'
           f'<p style="margin:14px 0 0;font-size:12.5px;line-height:1.5;color:{MUTED}">Or open this link: '
           f'<a href="{escape(link)}" style="color:{accent};word-break:break-all">{escape(link)}</a></p>') if link else ""
    coach = escape(info["coach"])
    sign = (f'<tr><td style="padding:0 28px 26px"><table role="presentation" width="100%" cellpadding="0" '
            f'cellspacing="0" style="border-top:1px solid {LINE}"><tr><td style="padding-top:18px">'
            f'<div style="font-size:14px;color:{MUTED}">Stay strong,</div>'
            f'<div style="font-size:15px;font-weight:700;color:{INK};margin-top:2px">Coach {coach}</div>'
            f'<div style="font-size:13px;color:{MUTED}">{gym}</div></td></tr></table></td></tr>') if coach else ""
    links = [(lbl, _url(info[k])) for k, lbl in (("instagram", "Instagram"), ("youtube", "YouTube"),
                                                   ("website", "Website")) if info[k]]
    link_row = " &middot; ".join(f'<a href="{escape(u)}" style="color:{accent};text-decoration:none;font-weight:600">'
                                 f'{lbl}</a>' for lbl, u in links)
    contact = " &middot; ".join(escape(x) for x in (info["address"], info["phone"]) if x)
    return f"""<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{escape(subject)}</title></head>
<body style="margin:0;padding:0;background:{BG};font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:{BG}"><tr><td align="center" style="padding:28px 14px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px;background:#ffffff;border:1px solid {LINE};border-radius:16px;overflow:hidden">
<tr><td style="background:{accent};padding:20px 28px"><table role="presentation" cellpadding="0" cellspacing="0"><tr>
<td style="padding-right:12px;vertical-align:middle">{logo}</td>
<td style="vertical-align:middle"><div style="font-size:17px;font-weight:800;color:{on}">{gym}</div>{tagline}</td>
</tr></table></td></tr>
<tr><td style="padding:28px 28px 10px">
<h1 style="margin:0 0 14px;font-size:21px;line-height:1.35;font-weight:800;color:{INK}">{escape(subject)}</h1>
{_paragraphs(body)}{cta}
</td></tr>
{sign}
</table>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px">
<tr><td align="center" style="padding:18px 10px 0;font-size:12px;line-height:1.6;color:{MUTED}">
{f'<div>{link_row}</div>' if link_row else ''}{f'<div>{contact}</div>' if contact else ''}
<div>You get this email from {gym}. You can change which emails you get in the app's notification settings.</div>
</td></tr></table>
</td></tr></table>
</body></html>"""
