# D-97 · Packages: built in the client profile, the only way to give a client plans

**Date:** 2026-12-01 · **Asked by:** Probid (tracker N + "package page nahi banana hai … client profile me hi builder
rakhna hai … builder tab me jese workout plan ka builder open hota hai vesa hi … client ki profile in client panel me
… konsa package hai, us package ki duration … ache se")

## Decision
- **No library Packages page.** A package is built for one client inside the client profile. The old D-55 package
  library stays hidden; table `packages_clientpackage` replaces it.
- **Client profile → "Package" tab** (was "Plans"). Its first segment, "Package", shows:
  - the running package: name, status, service type, Week N of M, price, progress, dates, days left, Length /
    Amount paid / Paid on / Set by, "What X gets" (workout, meals, supplements, habits), Edit details, ⋯ End package today;
  - an At-risk banner from 10 days before the end;
  - Up next: a Scheduled package (Remove) and Drafts (Schedule in the last 15 days, Edit, Delete), New package;
  - Past packages.
- **The builder opens in place of the tab** (like the workout plan editor). It has Back to package / Cancel / Save as
  draft / Assign or Schedule. Three cards:
  - Package details: name, price, service type, length 4 / 12 / 26 / Custom (1–52 weeks);
  - What comes with it: workout, meal plan, supplements, habits;
  - Start and payment: start date, Notify client, amount paid + payment date (a record only), note.
  Header "New package" (and ⋯ → New package) opens it.
- **Only through a package.** The header "Assign plan" menu, "Assign new plan" and "Choose next plan" are gone. The
  library pages' "Assign to clients" buttons are hidden (`plansViaPackageOnly` in `lib_common.dart`; the code stays
  for later). Inside a running package the coach can still edit, replace or end a plan, and an empty slot has "Add to
  package". Without a package the empty slot says "Plans come with a package" with New package.
- **Rules.**
  - One package runs at a time. While one runs, a new one is a Draft; it can be Scheduled only in the last 15 days and
    then starts the day after.
  - Status: Draft → Scheduled → Active → Ending soon (15 days) → Completed.
  - Everything starts on the start date, not before. Package habits replace the client's habits that day.
  - When the package has more weeks than the workout plan, the client's own copy gets the extra weeks, empty, for the
    coach to fill.
  - Alerts reach Vimal + the trainer at 15, 10 and 5 days (Team alerts → "Package ending"). "At risk: Package ends in
    N days" shows from 10 days.
- **Client app.**
  - Profile (phone) and My account (web) have a "My package" card: name, service type, weeks, Week N of M with a bar,
    days left, start / end, what it includes, the next package ("Next package starts on …") and past ones. No money.
  - More → Your plan gets a "My package" row.
  - Home's no-plan workout card says "Your plan starts on <date> with <package>" when one is waiting.
  - The Program / Plan dates rows left the Profile details (the package card has them).
- **Migration.** Every client's current plans became one Active package (packages 0002). Report:
  `python manage.py packages_report`.

## API
- `GET packages/options/`: builder pickers.
- `GET, POST clients/<id>/packages/`, then `PATCH, DELETE …/<pk>/` and `POST …/<pk>/schedule|end/`.
- `GET me/package/`. `me/account/` carries `package`; `me/home/` carries `package_starts`.
