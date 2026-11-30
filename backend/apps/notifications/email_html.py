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


def render_email(subject, body, *, link="", button="Open in the app", gym=None):
    gym = escape(gym or settings.APP_NAME or "Train With Vimal")
    base = (settings.FRONTEND_URL or "").rstrip("/")
    logo = (f'<img src="{escape(base)}/icons/Icon-192.png" width="36" height="36" alt="" '
            f'style="display:block;border-radius:9px;border:0">') if base.startswith("https://") else ""
    cta = (f'<table role="presentation" cellpadding="0" cellspacing="0" style="margin:8px 0 4px"><tr>'
           f'<td style="border-radius:10px;background:{ACCENT}">'
           f'<a href="{escape(link)}" style="display:inline-block;padding:12px 22px;font-size:15px;font-weight:600;'
           f'color:#ffffff;text-decoration:none;border-radius:10px">{escape(button)}</a></td></tr></table>'
           f'<p style="margin:14px 0 0;font-size:12.5px;line-height:1.5;color:{MUTED}">Or open this link: '
           f'<a href="{escape(link)}" style="color:{ACCENT};word-break:break-all">{escape(link)}</a></p>') if link else ""
    return f"""<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{escape(subject)}</title></head>
<body style="margin:0;padding:0;background:{BG};font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:{BG}"><tr><td align="center" style="padding:28px 14px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px">
<tr><td style="padding:0 4px 16px"><table role="presentation" cellpadding="0" cellspacing="0"><tr>
{f'<td style="padding-right:10px">{logo}</td>' if logo else ''}
<td style="font-size:16px;font-weight:700;color:{INK}">{gym}</td></tr></table></td></tr>
<tr><td style="background:#ffffff;border:1px solid {LINE};border-radius:16px;padding:28px 26px">
<h1 style="margin:0 0 14px;font-size:20px;line-height:1.35;font-weight:700;color:{INK}">{escape(subject)}</h1>
{_paragraphs(body)}{cta}
</td></tr>
<tr><td style="padding:16px 6px 0;font-size:12px;line-height:1.5;color:{MUTED}">
You get this email from {gym}. You can change which emails you get in the app's notification settings.
</td></tr>
</table></td></tr></table>
</body></html>"""
