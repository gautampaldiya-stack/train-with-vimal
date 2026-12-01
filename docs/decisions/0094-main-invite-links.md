# D-94 · Every trainer and Vimal has a main invite link

**Date:** 2026-12-01 · **Asked by:** Probid (tracker 78: "har trainer ka apna link"; Vimal ka bhi = app ka link; sign-ups Approvals me)

## Decision
- `InviteLink.is_main`: one per user (unique while not deleted). Made by `clients.services.main_link` when a trainer
  is created (and once for Vimal + active trainers who had none by migration `clients 0013`, and by `seed_demo`).
  Never made on a read: Probid 1 Dec, "ban jate hai trainer add hote hai tab". Code like `AMAN-4821`.
- A main link has no end date, no limit and always sends sign-ups to Approvals; PATCH ignores trainer / expires_at /
  max_uses / needs_approval on it. Vimal may DELETE any link, main ones too (Undo restores it; Probid 1 Dec); a
  trainer's DELETE of a main link answers 400 ("Only Vimal can delete a main link"). It can be turned off.
- Vimal's main link (`is_app`): sign-ups come with no coach (`ClientProfile.trainer = null`) and wait in Approvals,
  where Vimal picks the trainer.
- `GET invite-links/mine/` = the viewer's main link, 204 when there is none. The list puts main links first.
- Trainer deactivated: `move_links` gives all his links to the trainer who got all his clients, or to Vimal when the
  clients were shared out or kept. His main link becomes an extra link ("From <name>") of the new owner. Moving only
  some clients ("Move clients") leaves the links. A deactivated trainer's leftover link answers "off".
- App: Invite links modal opens the viewer's own main link (or the asked trainer's from Trainer profile ⋯ →
  Invite link); a main link shows an explainer in place of the settings; "Main link" badge; Delete on a main link only for Vimal.
