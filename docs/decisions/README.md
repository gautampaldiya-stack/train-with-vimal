# Decisions

One file per decision. Add a new file for every new decision (next number), and a line in `../changes.md` if it changes an older one.

| # | Decision | Date |
|---|---|---|
| [D-132](0132-remaining-pick-day.md) | Remaining → Start as today opens a dropdown: start now on today, log it for its own day, or log it on another day of this week before today (counts for its own day, `for_date`); one workout a day | 2026-12-26 |
| [D-131](0131-logs-live-daily-form-forms-tab.md) | Client profile Logs: daily table columns = live daily form questions (+ all answers in drawer), weekly rows by own due date (early ones show), Forms tab lists the daily check-in | 2026-12-23 |
| [D-130](0130-checkin-day-answers-whole-numbers.md) | Daily check-in: each day keeps its own answers (no saved copy of today on yesterday), daily numbers count only when typed (no false "Answer … first"), Whole number / Decimal allowed per Number question, Steps always whole | 2026-12-23 |
| [D-129](0129-remaining-exercises-later.md) | Remaining exercises of a finished workout: "Remaining" + Log now on the day card and in Edit workout, logged later as their own log (`part_of`); ? opens the exercise page; Start sheet from Remaining shows the day's own workout | 2026-12-23 |
| [D-128](0128-follow-ups-rating-reason-option-detail-steps.md) | Follow-ups: reason under a rating below a cut-off, a question per picked option, inline in the card; Steps tag fills from and saves to the Steps habit | 2026-12-23 |
| [D-127](0127-number-answer-and-type-test.md) | Number answers are typed (no − / +), daily forms can't hold photo / body measurements, fixes from the every-type test | 2026-12-22 |
| [D-126](0126-home-yesterday-checkin.md) | Home Check-ins card shows yesterday's unsent daily check-in (open until tonight) as its own Fill now row | 2026-12-22 |
| [D-125](0125-home-screen-widgets.md) | Phone home-screen widgets (client: Today, Water + Log water popup, Workout, Food); widget key; Android built, iPhone next | 2026-12-21 |
| [D-111](0111-store-readiness.md) | Store readiness: no gallery permission (photo picker), release keystore, public Delete your account page, trainer can ask to delete, iPhone back swipe, text size cap, haptics | 2026-12-06 |
| [D-01](0001-flutter-for-android-ios-and-web.md) | Flutter for Android, iOS and web | 2026-10-14 |
| [D-02](0002-django-drf-postgresql-celery-redis-channels.md) | Django + DRF + PostgreSQL + Celery/Redis + Channels | 2026-10-14 |
| [D-03](0003-login-with-email-or-mobile-password-always.md) | Login with email **or** mobile, password always | 2026-10-14 |
| [D-04](0004-outbound-email-in-app-push-realtime-now-whatsapp-s.md) | Outbound: email + in-app + push + realtime now; WhatsApp/SMS later via `.env` | 2026-10-14 |
| [D-05](0005-no-independent-coaches-saas.md) | No independent coaches / SaaS | 2026-10-14 |
| [D-06](0006-client-food-tab-combined-clientmealnutrition-page.md) | Client Food tab = combined `ClientMealNutrition` page; old ClientFood/ClientNutrition not built; ClientFoodLog stays | 2026-10-14 |
| [D-07](0007-client-logging-is-offline-first-outbox-idempotency.md) | Client logging is offline-first (outbox + `Idempotency-Key`, server accepts back-dated logs up to 7 days) | 2026-10-14 |
| [D-08](0008-data-stored-in-full-detail-as-the-screens-show-sna.md) | Data stored in full detail, as the screens show (snapshots of names/macros on logs, set-level workout data) | 2026-10-14 |
| [D-09](0009-tree-editors-save-the-whole-tree-update-rows-by-id.md) | Tree editors save the whole tree, update rows by id | 2026-10-14 |
| [D-10](0010-questions-that-already-have-answers-are-hidden-is.md) | Questions that already have answers are hidden (`is_removed`), never deleted | 2026-10-14 |
| [D-11](0011-every-screen-responsive-phone-tablet-desktop.md) | Every screen responsive (phone, tablet, desktop) | 2026-10-14 |
| [D-12](0012-realtime-websocket-while-the-app-is-open-fcm-push.md) | Realtime: WebSocket while the app is open, FCM push when closed | 2026-10-14 |
| [D-13](0013-branches-working-develop-main-commits-by-gautam-on.md) | Branches `working` → `develop` → `main`; commits by Gautam only | 2026-10-14 |
| [D-14](0014-client-setup-steps-vs-staff-checklist.md) | Client setup steps vs the staff checklist | 2026-10-14 |
| [D-15](0015-account-links-pages-and-lifetimes.md) | Account links: full pages, lifetimes from the boards, invite end reasons | 2026-10-15 |
| [D-16](0016-train-tab-and-workout-logger.md) | Train tab and workout logger: blocks, saving, Log more sets, discard | 2026-10-15 |
| [D-18](0018-habits-page-week-grid.md) | Habits & supplements page: week grid from the server, water through the water log | 2026-10-15 |
| [D-19](0019-checkins-page.md) | Check-ins page: due Sunday 6 pm, missed rows from the server, photos through the outbox | 2026-10-15 |
| [D-17](0017-train-day-tap-history-pause.md) | Train: day tap, one-exercise history, Use last time, timer stops when leaving | 2026-10-15 |
| [D-20](0020-food-page-photo-offplan-custom.md) | Food page: meal photo with Mark as eaten, off-plan reason, custom food per serving | 2026-10-15 |
| [D-21](0021-progress-tab.md) | Progress tab: one `me/progress/` answer, History endpoint, photos by data URL | 2026-10-16 |
| [D-22](0022-body-measurements.md) | Body measurements: one values map, 12 keys + body fat, coach picks the set | 2026-10-16 |
| [D-23](0023-more-tab.md) | More tab: one account answer, my activity, change lines, export, report, own quiet hours, photos every N weeks | 2026-10-16 |
| [D-24](0024-measurements-in-checkin.md) | Body measurements asked in the photo-week check-in, saved to Progress | 2026-10-16 |
| [D-25](0025-measurements-once-per-period.md) | Measurements: one entry per period, no date chips, edits change it | 2026-10-16 |
| [D-26](0026-client-library.md) | Client Library: notes and sources on shares, New / Done / Saved per client, in-app video | 2026-10-16 |
| [D-27](0027-media-in-app.md) | Media in the app: in-app video, picture zoom, real PDF pages, exercise media, link kind | 2026-10-16 |
| [D-28](0028-youtube-in-app.md) | YouTube plays inside the app (Library + exercise guide), short picture box, demo videos ship with the code | 2026-10-16 |
| [D-29](0029-about-and-home-hero.md) | Client About page reads contact and coach from gym settings; phone Home uses the hero | 2026-10-16 |
| [D-30](0030-trainer-dashboard.md) | Trainer dashboard; one check-in queue so trainer, admin and client numbers match | 2026-10-16 |
| [D-32](0032-trainer-my-clients.md) | Trainer My clients: Next check-in rule, export selected, Edit details, no AV | 2026-10-16 |
| [D-33](0033-input-rules-filter-menu-titles.md) | Fields take only their type (phone, number, kg, email); filter side menu; Export off; tab titles + favicon | 2026-10-16 |
| [D-34](0034-trainer-client-profile.md) | Trainer client profile: 9 tabs, plan / meal / supplement / habit assign, logs, history, forms copies | 2026-10-17 |
| [D-35](0035-trainer-checkins.md) | Trainer Check-ins page: list + review panel, daily check-in view, better / worse colours | 2026-10-17 |
| [D-36](0036-onboarding-coaching-form.md) | Onboarding = the gym's coaching form in 9 steps; answers are profile fields, edited in Edit profile, shown in About | 2026-10-17 |
| [D-37](0037-per-client-swaps-and-supplements.md) | Food swaps per meal item (client copy), supplements get a client copy, adherence counts the followed plan | 2026-10-17 |
| [D-38](0038-trainer-calendar-and-me.md) | Trainer Calendar (week / day, sessions, working hours) and My profile (6 tabs), numbers match the dashboard | 2026-10-17 |
| [D-39](0039-programs-library-and-edit-rights.md) | Programs page + Program builder; a trainer changes only programs they made (or all with Edit gym templates), sees only own clients, Delete has Undo | 2026-10-20 |
| [D-40](0040-exercise-library-rules.md) | Exercises: built-in read-only (Duplicate to edit), custom needs "Add custom exercises", cover upload, YouTube check, Add to program in every week, trainer sees own client counts | 2026-10-20 |
| [D-41](0041-login-panel-and-phone-testing.md) | Web login side panel 40 / 60 with a faded blue; help sheets open at once; real-phone testing (laptop IP, cleartext in debug); Android compileSdk 37 | 2026-10-21 |
| [D-42](0042-real-cover-frames-card-menu-tooltips.md) | Exercise cover frames are real stills (ffmpeg / YouTube), program card ⋯ menu, tooltips on every unclear button | 2026-10-21 |
| [D-43](0043-builder-save-and-assignment-history.md) | Program builder: Save changes / Discard, ask before leaving, week ⋯ menu; assignment Undo leaves no history; Unassigned label; who made a program | 2026-10-21 |
| [D-44](0044-nutrition-rights-food-library-meal-builder.md) | Nutrition & foods: who may change a meal plan, delete Undo, food library rules, Excel import, meal plan builder draft + Publish | 2026-10-21 |
| [D-45](0045-habits-own-items-and-media-in-app.md) | Trainers make and change their own habits and supplement plans; habit editor look; Content videos, pictures and PDFs open inside the app | 2026-10-22 |
| [D-46](0046-client-profile-missing-parts-and-toolbar-rule.md) | Client profile: target date, health over time, stock history, form-check video, body map; toolbars wrap, chip rows scroll | 2026-10-22 |
| [D-47](0047-admin-clients-and-approvals.md) | Admin Clients and Approvals: one Clients page for both roles, admin profile extras (password, change trainer), Add client, invite links, Approvals with review drawer | 2026-10-22 |
| [D-48](0048-admin-trainers-calendar-activity.md) | Admin Trainers, Trainer profile, team Calendar and Activity log: reuse of My profile and trainer Calendar with an admin mode, `?tab=` routes, list filters never touch a trainer's own routes | 2026-10-22 |
| [D-49](0049-client-forms-from-coach.md) | Client fills the forms the coach sends (Check-ins cards + `/checkins/forms/<id>`), admin Check-ins reuse, notification links fixed, PAR-Q stays a Forms form | 2026-10-22 |
| [D-50](0050-admin-forms-and-builder.md) | Admin Forms & check-ins and Form builder: real DB forms (new onboarding questions), drafts on a published form until Publish, how it is sent, answers so far | 2026-10-22 |
| [D-51](0051-admin-automations-and-builder.md) | Admin Automations list and builder: one page for new / edit, nothing saved until Save as draft / Turn on, board trigger settings and text, Not ready list, Last 30 days | 2026-10-22 |
| [D-52](0052-admin-emails-and-alerts.md) | Admin Emails & alerts: board words for built-in messages, where each is used, team alerts really pick the channels, daily digest, sender, list → editor on narrow screens | 2026-10-22 |
| [D-53](0053-admin-settings.md) | Admin Settings: gym profile, regional defaults for new clients, branding draft / Apply, roles matrix with locked cells, integrations that really switch WhatsApp, email domain and health data | 2026-10-22 |
| [D-54](0054-feedback-oct23-access-and-polish.md) | Gautam's 23 Oct feedback: trainer Automations + Assign clients access, PUT fix, social links, hidden timezone / language / health / digest, Duplicate asks first, no cut headers, tooltips, lists scroll after 5 | 2026-10-23 |
| [D-55](0055-from-address-packages-icon-deploy.md) | From address in Integrations, packages hidden, app icon + splash, one-domain Docker deploy behind CloudPanel, develop auto-deploys | 2026-10-23 |
| [D-56](0056-push-notifications-in-the-app.md) | Push notifications in the app (Android + web, iOS later): register after login, remove on log out, tap opens the page; Firebase keys in app/firebase.json and secrets/, never in git | 2026-10-23 |
| [D-57](0057-admin-is-also-a-trainer.md) | Admin is always a trainer too (profile made on save + migration), so invite links work when there are no trainers | 2026-10-24 |
| [D-58](0058-notification-toast-bell-count-settings-logout.md) | Toast for each new notification while the app is open, unread count on every bell, Log out in admin Settings, seed_demo works with the live admin | 2026-10-24 |
| [D-59](0059-staff-notifications-page.md) | Notifications page for admin and trainer (/notifications): All / Unread, rows by day, open, mark read / unread, delete with Undo, live, Show more; bell → See all | 2026-10-24 |
| [D-60](0060-notifications-for-every-change.md) | Live socket reconnects with a fresh token; coach / client / admin notifications for check-ins, bests, goals, missed workouts, plan changes and ends, joins and deletions; email links use the live site; admin My profile | 2026-10-24 |
| [D-80](0080-push-works-on-phones.md) | Push reaches the phone: device token moves to the logged-in account (no 400), only dead tokens dropped, no bogus Android channel, every device tried, push starts for waiting accounts and after Allow, FCM project from the key file, `push_test` | 2026-10-28 |
| [D-81](0081-plan-save-null-id-exercise-picker.md) | Client plan saves with a newly added exercise (null id = new row); exercise picker 50 a page, server search after typing stops (400 ms), muscle tabs on the server | 2026-10-29 |
| [D-82](0082-shared-calculation-module.md) | Phase 1: one calculation module (`apps/common/calc.py`) for volume, duration, rest, records (Epley e1RM) and nutrition totals; food log stored unrounded, rounded only when shown | 2026-10-29 |
| [D-83](0083-food-states-and-meal-photos.md) | Phase 3: each planned food has its own state (eaten / skipped / not logged yet), a skipped meal changes only on her tap, meals show eaten vs planned, up to 4 photos a meal, no daily target in the trainer's meal plan editor | 2026-10-29 |
| [D-84](0084-phone-back-button.md) | Phase 4: Android back follows the app's parents (sub-page → section, tab → Home, More pages → More → Home) and ends at an exit sheet with Resume workout; client bottom bar only on main tabs | 2026-10-29 |
| [D-85](0085-ui-polish-motion-status-bar.md) | Phase 5: 3-dot menu icons, dark status bar icons by default (hero pages light), one motion set 200–300 ms with reduce motion (pages, press, fields, menus, sheets, list rows) | 2026-10-29 |
| [D-86](0086-food-target-meal-lock-photos.md) | Food target = assigned foods, no meal target, meal opens 30 min before its time, Did you eat / change / un-log confirms, portrait phones, Add photos tabs, photos editable on the day only, bigger launcher icon | 2026-10-30 |
| [D-87](0087-home-layout-and-train-strip.md) | Phase 6: Edit home on Home (drag, ✕, Add card, saved in DB), Check-in / Progress summary / Weekly adherence / Rest timer (web) cards, one-button Workout card, Train strip weekday + date only, logger Load switch removed | 2026-10-30 |
| [D-88](0088-question-progress-tags.md) | Progress tag on form questions (Weight, Height, Body fat, Muscle mass, sizes, scales): any form can feed weigh-ins, profile and measurements | 2026-10-31 |
| [D-89](0089-workout-logger-strong.md) | Workout logger rebuilt Strong-style: one page, start sheet, mini bar (workout never stops on leave), notification actions, keypad, Previous, W / D / F set types, focus metric, form video on finish, BPM instead of km, segments, Congratulations page; Edit exercise drawer uses a draft | 2026-11-16 |
| [D-90](0090-rest-timers.md) | Rest timers: Working / Warm-up / Drop per exercise (coach plan, client default per exercise), per-set rest, coach lock, Strong rest sheet, planned vs actual rest, sound & vibration toggles | 2026-11-16 |
| [D-91](0091-plan-set-rests.md) | Plan: one set's own rest and an extra timer after it (M75), set in the library plan and the client plan editor, run by the logger | 2026-12-01 |
| [D-92](0092-rest-day-exercises.md) | Rest day can carry exercises (cardio, mobility); they count like a normal workout | 2026-12-01 |
| [D-93](0093-meal-plan-from-foods-and-scrolling.md) | Meal plan calories / macros from the foods, per-client water target, mouse wheel on chip rows, scrollbar gutter | 2026-12-01 |
| [D-95](0095-send-notification.md) | Send notification: button + modal on client profile and Clients list (one, picked or all) | 2026-12-01 |
| [D-96](0096-weeks-swap-copy-alternatives.md) | Plan weeks in client edit, Copy week to…, Import from a plan, Swap days (client + coach), exercise alternatives | 2026-12-01 |
| [D-94](0094-main-invite-links.md) | Every trainer and Vimal has a main invite link; links follow when a trainer leaves | 2026-12-01 |
| [D-98](0098-meal-plan-week.md) | A meal plan is one week (Mon–Sun) that repeats: day strip, Apply to every day, Copy day / meal to… in the builder and the client copy; numbers = week average | 2026-12-01 |
| [D-112](0112-live-sync-offline-replace-splash.md) | Data fresh on every page after any change (one Fresh stream + server `data_changed`), Saved offline bar / badges, "not saved" with Retry / Discard + phone notification, outbox never blocks on one bad write, food Replace (skip + add in one save), no meal "Opens at" lock, start splash with loading + text | 2026-12-07 |
| [D-121](0121-automation-time-resend.md) | Scheduled automations (Every day / week / On a date): moving the time sends again the same day, a late poll in the hour still sends, once | 2026-12-14 |
| [D-122](0122-ci-yml-pr-deploys.md) | One ci.yml; backend / frontend checks + deploys; deploy through a working → develop PR with a merge commit | 2026-12-15 |
| [D-123](0123-ios-live-activity.md) | iPhone workout Live Activity (lock screen + Dynamic Island): same text and buttons as the Android ongoing notification, clocks on the phone (no push), widget extension WorkoutLive made once in Xcode | 2026-12-18 |
| [D-124](0124-my-package-pages.md) | My package page (current / upcoming / past, workout + meal plan week by week with changes and Done / Missed), upcoming plans always shown, exercise page + what was done, Home "Your plan starts", food history by the day's plan, check-ins only while a plan runs | 2026-12-19 |
| [D-120](0120-settings-wording-activity-log.md) | Settings: Your appearance next to Default theme, TWV logo, Business profile, small Regional card, Roles buttons top right; no "gym" wording anywhere; no grey text boxes; Activity log full width, pager, no Export, rows and drawer in plain words (before → now, workout sets / time / volume) | 2026-12-13 |
| [D-119](0119-branding-sync-automation-recipients.md) | Branding Apply reaches every open app at once (realtime + resume), Default theme for everyone who never picked one; automation time to the minute (5-min poll), saved message in a new automation, one text for every channel, trainers as recipients (schedule triggers), {{gym_name}} = gym name | 2026-12-12 |
| [D-118](0118-coach-swap-later-weeks-toggles.md) | Coach swaps two days of this or a later week (8 weeks) with a before / after preview; toggles ask to confirm, new clients start with check-ins off; water target in ml or L; Import list shows the client's own plans; This week loading | 2026-12-11 |
| [D-117](0117-report-problem-plain-messages.md) | Report a problem with the unsaved errors + photo (More row, Not saved sheet, admin email); messages as icon + bold line, never a grey box; white client ground; Train day cards with shadow, no border; coach note inside the day card | 2026-12-11 |
| [D-116](0116-week-strip-dial.md) | Phone week strip as a dial on Home, Food, Train: no card, edge to edge, picked day in a dark round, ends fade | 2026-12-10 |
| [D-115](0115-train-week-list-phone.md) | Phone Train page as a week list (design B): row per date, tapped day opens its white card, Rate it as a line, smooth scroll; old strip layout kept behind a switch; web unchanged | 2026-12-09 |
| [D-114](0114-flexible-week-remaining.md) | Flexible week: any workout of this week on any day (Start as today), one a day, only on finish; Remaining page next to History; moved day empty with one line; Swap day removed for clients; admin "This week" (each date, Remaining, moved) | 2026-12-09 |
| [D-113](0113-catch-up-workout-swap-button.md) | Missed workout of this week done later: logged on the real day (`for_date` = planned day it covers, counts done there), rest day never moves, last week never; Swap day button on today's card (⋯ removed); "Contact to the Management" wording | 2026-12-09 |
| [D-102](0102-exercise-page-and-progress-chart.md) | Exercise page: video on top, How to / Form cues / Muscles as sections (no tabs); client Progress chart has metric chips (Weight, Body fat, Waist …) | 2026-12-02 |
| [D-103](0103-logger-order-groups-help-contact.md) | Logger shows groups (Core / Strength / Superset …) and the client can reorder (saved on the workout, `WorkoutLog.order`); Help & support WhatsApp + gym hours edited in Settings → General | 2026-12-02 |
| [D-104](0104-automation-one-page-emails-list.md) | New automation is one page (When with real date / time pickers, Who: all / trainer / pick, Title + Message + channels, optional send again after N days, preview + plain words); old step automations keep the old builder. Emails & alerts = one list with On / Off, Edit drawer and Preview (`MessageTemplate.on`) | 2026-12-02 |
| [D-105](0105-client-units-everywhere.md) | Client units (kg/lb, cm/in, L/fl oz) apply on every client screen and in server texts for that client; stored values stay kg/cm/ml, weights now 2 decimals; Units & preferences row back, Week starts on removed; staff always kg | 2026-12-02 |
| [D-108](0108-account-deletion.md) | Account deletion: admin Delete now (type the name) / Keep account, deleted 14 days after the request by a nightly job; one Activity log row keeps the name and payments | 2026-12-02 |
| [D-109](0109-dec5-logger-history-legal-week-edit.md) | 5 Dec list: logger rest inline, keypad, no RPE, drag reorder; edit any day of this week (+ last Sunday on Monday) with "Added <day>"; history pages; Privacy/Terms pages admin-editable; theme on More; Package starts/ends automations | 2026-12-05 |
| [D-110](0110-reflect-pills-rest-box.md) | Changes by coach / admin reach the client app and other staff live (`reflect.py`, tracker 80); choice options as pill grid; rest time box on web + Edit page; onboarding photos in the summary | 2026-12-05 |
| [D-107](0107-client-dark-theme-brand-colour.md) | Client dark theme (Light / Dark / Like my phone in Units & preferences), log-in pages follow the phone, one brand colour from Branding on client and staff screens; coach / admin pick theirs in My profile → Account | 2026-12-02 |
| [D-106](0106-book-session-profile-client-web-widths.md) | Book session on the client profile (Coaching card + ⋯ menu → Calendar's New session drawer with the client picked; admin gets their trainer too). Client web pages in two centred widths: main 1080, pages opened from them 760, one back-link header; Compare weeks cards short | 2026-12-02 |
| [D-101](0101-package-builder-only.md) | Packages start on a Monday; plans are added / changed only in the package builder (Edit package opens it, searchable plan lists, "was X → now Y"); Package row in History | 2026-12-02 |
| [D-100](0100-circuit.md) | Circuit in a plan day: shared name / rounds / rests on its exercises, sets = rounds; Add / Edit circuit drawer; logger round by round with auto round, rests and round time; history and coach log by round | 2026-12-01 |
| [D-99](0099-exercise-drawer.md) | The coach sees an exercise in a drawer (About · History · Charts · Records, same widget as the client's page); no Logs → Exercises tab; Edit exercise uses the program builder's form | 2026-12-01 |
| [D-97](0097-packages-per-client.md) | Packages built in the client profile (no library page), the only way to give plans; client sees My package | 2026-12-01 |
| [D-31](0031-trainer-activity-and-fixes.md) | Trainer Activity card, stat cards fill the row, menus fit the screen, readable guides | 2026-10-16 |
