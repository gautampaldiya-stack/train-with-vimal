# D-95 · Send notification: one client, picked clients or all

**Date:** 2026-12-01 · **Asked by:** Probid (tracker O: "tab ki tarah nahi rakhna, modal bana do btn de do... clients list page me bhi... sent to all")

## Decision
- Not a client-profile tab: a **Send notification** button + modal.
  - Client profile: bell icon button next to ⋯ (on the phone it is in ⋯ → Send notification). Sends to that client.
  - Clients list (admin and trainer): "Send notification" button (icon only on a compact top bar). Send to
    **All clients** (a trainer: all his clients) or **Pick clients** (search, Everyone row, ticks).
- Modal: Title (2–50), Message (2–500), Send by Push and / or In-app (at least one). Push shows the first lines of a
  long message; the app's bell shows all. Below: **Sent before** (date, who, channels, sender; on one client also
  "no phone app" when Push was skipped and "read").
- Backend: each send is a normal `Notification` with event `coach_message` (route `/home`), data `{batch, channels,
  count}`; a send to many is one row in the history (same `batch`). Only active clients the sender can see
  (`visible_clients`): a trainer can't reach another trainer's client (404 / dropped). Activity log "sent a
  notification" for up to 50 clients per send.
- Endpoints: `GET/POST clients/<id>/notifications/`, `GET/POST clients/send-notification/` (GET = clients that can
  be picked + history).
- Email and WhatsApp are not offered here (Probid: not needed). Automations get their own direct "Title + Message"
  step later, with the simpler automation builder (after N, O, P, Q).
