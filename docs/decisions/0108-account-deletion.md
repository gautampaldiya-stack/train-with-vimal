# D-108 · Account deletion: admin Delete now / Keep account, deleted after 14 days

**Date:** 2026-12-02 · **Asked by:** Probid (tracker 70e "Account delete, admin ke 2 options"; plan OK'd 2 Dec:
"ok ye plan sahi hai.. karo").

## Client
- More → Privacy & security → Delete account (unchanged): 14 days to cancel; the More banner has Cancel deletion.
- New: when the app opens (Home, once per run) a client with a request gets "Your account is being deleted ·
  Everything you logged goes on <day>. Want to keep your account?" with **Cancel deletion** / Not now.

## Admin and coach
- Badge **Deleting** in the Clients list and **Deletion requested** on the client profile (`badge` = `deleting`;
  the row also has `deletion_requested_at` and `deletes_on`).
- Profile bar "<first> asked to delete their account · Their data goes on <day> unless they cancel." The coach sees
  only the bar. The admin also has:
  - **Keep account** (confirm): `POST clients/<id>/keep/`, the request is cleared, the client gets "Your account
    stays" (in-app, push, email), Activity log "kept the account of".
  - **Delete now**: modal, type the client's name (spaces / case don't matter), `POST clients/<id>/erase/`
    `{"confirm": name}`. Only on a client who asked (400 `not_requested` otherwise), only the admin (403).

## Deleting (`apps/clients/deletion.py`)
- `erase_client`: the coach and admin get "<name>’s account was deleted" first, then the user row is deleted and
  everything that hangs on it goes with it (logs, check-ins, photos, packages, sessions, login).
- What stays: one Activity log row "deleted the account of <name>" (no client link) with `meta.payments`
  (package, amount paid, paid on) and `meta.when` (admin / after 14 days).
- Nightly 03:30 `purge_deletion_requests`: clients whose request is 14 days old.

## Tests
`tests/test_account_deletion_d108.py`: delete now with the typed name, needs a request and the admin, keep account
tells the client, the job deletes only after 14 days and leaves the log row.
