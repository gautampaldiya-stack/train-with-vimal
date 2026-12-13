# D-120 · Settings tidy-up, no "gym" wording, readable Activity log

Date: 2026-12-13 · Asked by Probid (after the D-119 deploy)

## Settings
- **Branding:** "Your appearance" (Light / Dark / System, the admin's own pick, saved at once) sits next to Default
  theme. The admin's My profile → Overview no longer has the Appearance card (trainers keep it; they have no Settings).
- **Default theme** = what everyone sees the first time they open the app; anyone who picks their own keeps it
  (Probid 13 Dec). No reset of earlier picks. Units tabs are only as wide as their labels.
- **Logo:** with no uploaded logo the Branding card and the preview show the app's Train With Vimal logo, not initials.
- **General:** "Business profile" / "Business name" / "Working hours"; page sub "Your details and the defaults…".
  Regional & defaults is a small card in the side column under Privacy & terms.
- **Roles & access:** Open trainers / Open clients sit at the top right of the card title; the three cards share one height.

## No "gym" in the app
This is a coaching platform, not a gym (Probid). Every label, hint, toast and server message that said gym now says
business / coaching team / your coach / admin / in person / master templates. Kept: the third-party credit
"Gym visual" and code names (`gym` app, `{{gym_name}}`, `mode = gym`). Live data (old package names, places) is not changed.

## Grey boxes
Text never sits in a grey box inside a card (Probid). `FmNote` is plain icon + text; the Integrations note and the
Activity detail drawer have no grey boxes.

## Activity log
- Same width as the other admin pages; Export removed; numbered pages (`?page=` on `activity/`, other feeds keep the cursor).
- Each row's second line comes from the server (`line`): branding "Brand colour: Blue (#2563EB) → Green (#16A34A)",
  "Default theme: Light → Dark"; a client's preferences "Weight: kg → lb"; a finished workout "Lower A · 12 of 12 sets ·
  55 min · 3,940 kg" (workout rows now store `seconds` + `volume_kg`). Readable text colour, not faint grey.
- Detail drawer: one sentence (who, what, when, where: "… on Sun, 13 Dec at 4:47 pm, on the web.") instead of
  When / By / From tiles; numbers as a "Summary" list; "What changed" lists each field before → now.
- Admin dashboard Recent activity: no tooltip on every row (only cut text shows one); a tap opens the same drawer.
  Trainer dashboard Activity rows open it too and use the same words.

## Also
Edit my details (trainer / admin): placeholders on every text field (name, mobile, email, city, experience, most clients).
