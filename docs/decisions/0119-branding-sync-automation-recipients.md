# D-119 · Branding reaches every app at once; automation time to the minute, saved messages, one text for all channels, trainers as recipients

**Date:** 2026-12-12 · **Asked by:** Probid, from Vimal's video ("branding phone me update nahi ho raha, sabse pehle
sahi karo", "default client theme us browser me bhi apply ho app me", time 10:15 / 10:35, template select, ek hi text
sab channel me, client + trainer dono ko bhejna).

## 1. Branding (colour + default theme)
- **Problem:** the app read the brand colour from `gym/` only when it started. A phone keeps the app in the
  background, so it never saw a new colour. The Default theme only set a *new* client's theme, so changing it did
  nothing for anyone already signed up.
- **Now:**
  - Apply / Reset sends a realtime `branding` event to **every** open app (new WebSocket group `everyone`, joined by
    every signed-in socket). The app sets the colour and reloads `auth/me` at once: client, trainer and admin, phone
    and web.
  - The app also reads `gym/` again on sign-in and whenever it comes back to the front (resume).
  - `User.theme_set` (migration `accounts 0004`): false = the person never picked a theme, so `auth/me` returns the
    gym's Default theme. Saving Light / Dark / Like my phone in their own app sets it to true, and their pick stays.
    The migration marks people whose theme was already different from the gym default as `theme_set` (they chose it).
  - Settings → Branding label is now **Default theme** (was "Default theme for clients"); the helper line and the
    Apply toast say it reaches clients, trainers and you.
- Signed-out pages (log in, join, reset) still follow the phone (D-107).

## 2. Automation time
- The time picker always saved any minute, but `auClock` showed it rounded to :00 / :30, and the poll ran every 15
  minutes. Now the exact minute shows (10:35 am) and `poll_triggers` runs every 5 minutes with a 5-minute window, so a
  message goes at most 4 minutes late. The slow scans (no activity, missed check-in / workouts, streak, flat weight)
  still run only every 15 minutes. The old step builder's half-hour stepper is unchanged.

## 3. Saved message in a new automation
- Message card: **Use a saved message** dropdown (Your messages first, then Built-in; Access and Team groups left out).
  Picking one copies its title, text and on-channels into the automation (toast with Undo); it can still be edited
  there. A copy, not a link: editing the template later does not change the automation. Trainers (no access to
  Emails & alerts) do not see the dropdown.

## 4. One text for every channel; trainers as recipients
- Emails & alerts editor: **Same text on every channel** switch. On by default when the channels that are on
  already say the same thing (a new message has none yet). On = typing once fills Push, Email, WhatsApp and In-app
  (title = email subject). The limit is the shortest one of the channels that are on (Push 120). Off = each channel
  its own text, as before.
- One-page automation **Who gets it**: All clients · **All trainers** · **Clients and trainers** · A trainer's
  clients · **Pick people** (trainers listed first with "Trainer", clients with "Client · <coach>"). Trainers include
  Vimal (he coaches too). Audience values `trainers`, `everyone` (migration `automations 0004`); picked people may be
  trainers. Only the admin can send to trainers.
- Trainers get it **only with Every day, Every week or On a date** (the other triggers are about one client). The
  page shows a warning and Turn on refuses otherwise. The "send again" is skipped for staff (nothing to respond with).
  `{{coach_name}}` for a trainer is their own name.
- `{{gym_name}}` is now Settings → Gym profile name (was the fixed app name).

## Same day, after Probid's comments
- **Email look** (`email_html.render_email`): a Train With Vimal template. Header band in the gym's brand colour
  with the logo, name and tagline; subject, text and a brand-colour button; a sign-off "Stay strong, Coach <Vimal>,
  <gym>"; under the card the Instagram / YouTube / Website links, address and phone. A very light brand colour gets
  dark text. The Emails & alerts email preview (`EmMail`, also Sender → Clients see) draws the same, with the
  real gym name, tagline and links from `gym/`; `{{gym_name}}` in previews is the Settings name too.
- **Dark theme:** toast text used `AppColors.white`, which is the card colour (dark) on the dark theme, so the
  title vanished. Toasts (and the history chart's current-week chip) now use `onAccent` (always white). Warm,
  olive-looking dark greys (Settings card footer `hbSaveBg`, preview phone `hbPhone` and 17 more neutral tokens)
  are now neutral greys.
- **Automation desktop:** with two columns (≥ 900), the Pick people search + list sits on the right under In plain
  words; below that width it stays inside Who gets it.

## Evening, after Probid's second comments
- **Email = a note from the coach, simple:** logo + gym name on top; a white card with a thin 4 px top line in the
  brand colour (follows Settings -> Branding by itself); Coach Vimal's photo (or initials) with his role and the gym;
  the subject, an optional picture, the text, a brand-colour button and "Stay strong, Vimal"; links, address and
  phone under the card. No coloured header band any more.
- **Picture in a message:** `POST message-images/` (admin, or a trainer with automation access; JPG / PNG / WebP up
  to 5 MB, checked with Pillow) saves it under `message-images/` and returns its path + link.
  `MessageTemplate.image` (migration `notifications 0009`) and `Automation.image` (migration
  `automations 0005`) keep the path; only an uploaded `message-images/` file that exists is accepted. The email
  shows it under the heading (link from the notification's `data.image`). Emails & alerts editor and the one-page
  automation have **Picture** (Add a picture / Change / Remove); picking a saved message copies its picture too.
  Push and in-app do not show the picture yet.
- **Pick people card:** search, All / Trainers / Clients filter with counts, "N people picked" + Select all / Clear
  these, rows as padded boxes (avatar, name, Trainer / Client · coach line, tick) with a soft fill when picked.

## Late evening, Probid's third comments
- **Email redrawn, plainer:** no gym name line above the card, no coloured top border, no coach heading row at the
  top. Now: a plain white card with the subject, the text, the picture (only when the admin added one; it sits after
  the text), the brand-colour button, then "Stay strong," and a sign-off row (coach photo or initials, name,
  "role, gym"). Gym name, links, address and phone small under the card. Brand colour only on the button and links.
- **Footer (Probid):** the gym logo (uploaded PNG/JPG logo, else the app icon) above the gym name; Instagram /
  YouTube / Website as small rounded buttons; the old "Button not working? Open <long link>" line is now one short
  line "If the button does not open, use this link." (kept for mail apps that block buttons). The sign-off role
  uses only the title part of Settings' coach line ("Head coach · Online" → "Head coach"), because "Online" is
  for the About page.
- **Footer, round 2 (Probid):** logo and gym name on ONE line (not stacked); Instagram / YouTube / Website are icon
  tiles (Instagram-style gradient, red YouTube, dark globe for the website). They are PNGs in `app/web/email/`
  (served at `<site>/email/<name>.png`; mail apps do not show SVG); without an https site address the email falls
  back to text links. Each tile has its name next to it, centred: "Instagram", "YouTube", and the gym name for the
  website (Probid, final).
- **Pick people rows smaller:** 44 px high (was 54), avatar 26.

## Checked
- Backend: full suite green; new `tests/test_d119_branding_automation.py`.
- Browser (release build): admin Apply pink + Dark → client 390 and trainer 1024 changed live without reload; reload
  keeps it. Automation: 10:35 picked and shown, saved message filled, Pick people with trainers saved; 390, 600, 768,
  1024, 1280. Template editor same text 1280 and built-in (different texts, switch off) 390.
- Not checked: Flutter debug mode, the phone APK (needs Probid's PC build against the live server after a deploy).

## Deployed
- 2026-12-13: merged `working` → `develop` (live). Migrations accounts 0004, automations 0004 + 0005, notifications
  0009 run at api start. No `.env` change. Backend 602 tests green, `flutter analyze lib` clean.
