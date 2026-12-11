# D-117 · Report a problem, plain messages, white ground, cards lifted by shadow

**Date:** 2026-12-11 · **Asked by:** Probid.

## Report a problem (client)
- The **Not saved** sheet (sync bar → Details) has **Report this** next to "Go to the page". It opens the report
  sheet with **only those errors listed** (what was logged, the day, the server's message), an optional note and
  **Add a photo** (camera or gallery, up to 10 MB). Retry stays on every row as before.
- **More → Report a problem** is its own row ("An error or a bug? Send it to the management"): what kind of problem
  (plain radio rows, **no pills**), what happened, a photo, and a tick to send a picture of the page.
  More → Help & support keeps the contact rows; its Report row opens the same sheet.
- One sheet for both: `features/client/more/report_sheet.dart` `showReportSheet`.
- Backend: `POST me/report/` takes category `error` with an `errors` list (max 20, each
  `{label, day, message, code, status, method, path, at}`); the note is optional for an error report.
  `ProblemReport.errors` (JSON) keeps them; migration `accounts 0003`.
- The admin gets a bell notification and a **detailed email** on the admin's login email (client, errors, note,
  page, app version, photo link, report id). SMTP is already filled on the VPS (Probid).
- Not built: an admin page that lists the reports; reporting from the trainer / admin apps.

## Messages are never in a grey or tinted box
- Rule from Probid: a message on a card is a **round soft icon + one bold line + one lighter line**. No grey box,
  no blue bubble, no thin grey text. Widgets: `core/widgets/rest_note.dart` `CardLine` and `RestNote`.
- Used for: the rest day message (Home card, Train both layouts), a rest day that has exercises ("Rest day workout
  from <coach>"), and on the Train Layout 1 day card for Done / Missed on <day> / Planned for <day> and
  "Session with <coach>" (the session line sits above the buttons).
- The rest day card head is **soft violet**, not grey: token `AppColors.heroRest` (light and dark).
- Coach note: avatar, the coach's name, "Coach note for this workout", then the note as plain dark text. On the
  phone (Layout 1) it sits **inside the day card at the bottom, under the buttons**; on web it keeps its own card.

## Looks
- Client pages have a **white ground** in the light theme (`caBg` = white); the week dial's band is the soft grey.
- Train day cards are lifted by a **shadow, with no border**: the open day of Layout 2 (this replaces the brand
  border of D-115) and the day card of Layout 1 (radius 18). Both use `AppShadows.menu`.

## Checked
Backend tests (test_client_more.py: error report, validation, clients only), full suite, analyze clean, browser at
390 and 1024, dark theme for the Train cards.
