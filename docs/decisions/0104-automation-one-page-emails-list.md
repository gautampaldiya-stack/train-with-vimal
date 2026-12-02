# D-104 · Automation one-page builder; Emails & alerts simple list

**Date:** 2026-12-02 · **Asked by:** Probid (list of 2 Dec: "automation simple, ek page, real date + time picker,
steps ki list nahi" + Emails & alerts cleanup). Plan OK'd by Probid on 2 Dec (👍 + "ok hai").

## New automation = one page
- **New automation** (Automations → New) opens one page, no starters modal and no step list:
  1. **When to send** — name; trigger dropdown grouped Client / Schedule / Activity / Progress; the trigger's
     settings with a real **date picker**, a real **time picker** (any minute, not half hours), day chips and
     number steppers.
  2. **Who gets it** — All clients / A trainer's clients (pick the trainer) / Pick clients (search + tick; a
     trainer only sees their own clients, max 500).
  3. **Message** — Title (140) + Message (1000) with variable chips ({{first_name}}, {{coach_name}},
     {{gym_name}}), channels Push / In-app / Email (no WhatsApp: parked), and one optional line
     **"Send again after N days if no reply"** (1–30).
  - Side: **Preview** with sample names (Riya, coach Aman Verma) and **In plain words** ("Every Sunday at 6:30 pm,
    all clients get “…” by Push. If they don't reply in 2 days, they get it once more.").
  - Footer: Cancel (asks when changed) · **Save as draft** · **Turn on**. Missing things show in a warning box.
- Data: `Automation.simple = true` + `title`, `body`, `channels`, `resend_days`, `audience` (all / trainer /
  pick), `audience_clients` (migration `automations 0002`). No Step rows: the engine builds the steps on the fly
  (`engine.steps_of`): Send message → (Wait N days → Send again). `stop_on_response` is always on for a simple one,
  so a reply stops the second send. A message step with its own title / body is sent with
  `notifications.services.send_text` (no template).
- **Old step automations keep running** and open in the old builder (a); an automation keeps its kind (changing
  `simple` = 400). `/automations/new?starter=` still opens the old builder.

## Emails & alerts = one simple list
- Client messages tab is one list by group (Access / Coaching / Team). Each row: name, when it goes, channel icons
  (blue = on), **On / Off switch**, **Preview** (eye) and **Edit**. Off → badge "Off", toast with Undo.
- Sign-in and team messages (Access, Team groups) show **Always on**: the server refuses `on=false` for them
  ("Sign-in and team messages always go out.").
- **Edit** opens a drawer (phone: tall sheet): channel chips with on dot, Send by switch, Title / Email subject,
  Message, Insert variable, Preview, Where it is used; footer Reset to default (Delete for custom) + Save.
- **Preview** opens a modal: one tab per channel that is on, the message as Sana (sample) sees it.
- Data: `MessageTemplate.on` (default true, migration `notifications 0008`). `send_template` sends nothing when off.
- Team alerts and Sender tabs are unchanged.
