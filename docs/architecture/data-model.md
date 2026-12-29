# Data model

Generated from the Django models. Every field of every app model, with its type, link and choices. Read with `README.md` for the patterns.

## accounts

### User
One login for everyone. Email and mobile are each unique across ALL roles

| Field | Type | Notes |
|---|---|---|
| `password` | CharField |  |
| `last_login` | DateTimeField | optional |
| `is_superuser` | BooleanField | Designates that this user has all permissions without explicitly assigning them. |
| `id` | UUIDField |  |
| `email` | CharField | optional |
| `phone` | CharField | optional |
| `full_name` | CharField |  |
| `role` | CharField | choices: admin, trainer, client; indexed |
| `status` | CharField | choices: pending, active, paused, rejected, deactivated; indexed |
| `gender` | CharField | choices: female, male, other |
| `date_of_birth` | DateField | optional |
| `city` | CharField |  |
| `avatar` | FileField | optional |
| `email_verified_at` | DateTimeField | optional |
| `pending_email` | CharField |  |
| `password_changed_at` | DateTimeField | optional |
| `last_seen_at` | DateTimeField | optional |
| `deletion_requested_at` | DateTimeField | optional |
| `unit_weight` | CharField | choices: kg, lb |
| `unit_length` | CharField | choices: cm, in |
| `unit_water` | CharField | choices: l, oz |
| `timezone` | CharField |  |
| `week_start` | CharField | choices: mon, sun |
| `theme` | CharField | choices: light, dark, system |
| `share_photos` | BooleanField |  |
| `usage_data` | BooleanField |  |
| `is_active` | BooleanField |  |
| `is_django_staff` | BooleanField |  |
| `date_joined` | DateTimeField | indexed |
| `groups` | ManyToManyField | → Group; The groups this user belongs to. A user will get all permissions granted to each of their groups. |
| `user_permissions` | ManyToManyField | → Permission; Specific permissions for this user. |

Constraints: uniq_user_email_ci, uniq_user_phone, only_one_admin, user_has_email_or_phone

### UserSession
One row per logged-in device ("Where you are logged in").

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | ForeignKey | → User; indexed |
| `device_name` | CharField |  |
| `platform` | CharField |  |
| `ip_address` | GenericIPAddressField | optional |
| `city` | CharField |  |
| `user_agent` | CharField |  |
| `last_active_at` | DateTimeField |  |
| `revoked_at` | DateTimeField | optional; indexed |


### WidgetToken
Phone home-screen widget key (D-125): one per login session, only its SHA-256 kept; dies with the session.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | ForeignKey | → User; indexed |
| `session` | OneToOneField | → UserSession |
| `token_hash` | CharField | unique |
| `last_used_at` | DateTimeField | optional |

### OneTimeToken
Email verification, password reset and coach-made login links.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | ForeignKey | → User; indexed |
| `purpose` | CharField | choices: email_verify, password_reset, login_link |
| `token_hash` | CharField | unique |
| `email` | CharField |  |
| `expires_at` | DateTimeField |  |
| `used_at` | DateTimeField | optional |

### ProblemReport
Client More → Report a problem, or Not saved sheet → Report this (D-117). The admin gets it by email.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | ForeignKey | → User; indexed |
| `category` | CharField | choices: broken, numbers, idea, error |
| `text` | TextField | optional when `errors` are sent |
| `errors` | JSONField | the writes that did not save (list, max 20; D-117) |
| `screenshot` | FileField | optional |
| `page` | CharField |  |
| `app_version` | CharField |  |
| `resolved_at` | DateTimeField | optional |

## activity

### ActivityEvent
One timeline for the whole product: Activity log, trainer profile Activity tab,

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `actor` | ForeignKey | → User; optional; indexed |
| `actor_type` | CharField | choices: team, client, automation, system |
| `actor_label` | CharField |  |
| `source` | CharField |  |
| `kind` | CharField | choices: checkin, plan, workout, meal, body, client, content, session, team, system; indexed |
| `verb` | CharField |  |
| `target_type` | CharField |  |
| `target_id` | CharField |  |
| `target_label` | CharField |  |
| `change_from` | CharField |  |
| `change_to` | CharField |  |
| `client` | ForeignKey | → User; optional; indexed |
| `trainer` | ForeignKey | → User; optional; indexed |
| `meta` | JSONField |  |

### DismissedItem
Dashboard 'Needs action' rows a person closed with ×. Key is stable per row (e.g. 'approvals:5').

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `user` | ForeignKey | → User; indexed |
| `key` | CharField |  |
| `created_at` | DateTimeField |  |

Constraints: uniq_dismissed_item

## automations

### Automation


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField |  |
| `status` | CharField | choices: on, off, draft; indexed |
| `trigger` | CharField | choices: client_approved, plan_starts, plan_ends, package_ending, birthday, every_week, every_day, on_date, missed_checkin, misse; indexed |
| `trigger_config` | JSONField | Settings the trigger needs (D-51): days_before + time (plan_ends, package_ending), plan_type, weekday 0–6 + time, date + time, hours, count, days, weeks, form. Times "HH:MM" in half hours. |
| `scope_package` | CharField |  |
| `scope_trainer` | ForeignKey | → User; optional; indexed |
| `stop_on_response` | BooleanField |  |
| `starter` | CharField |  |
| `created_by` | ForeignKey | → User; optional; indexed |
| `simple` | BooleanField | one-page automation (D-104): no Step rows, the engine builds the steps |
| `title` | CharField | simple: message title (140) |
| `body` | TextField | simple: message (1000) |
| `channels` | JSONField | simple: list of push / in_app / email |
| `resend_days` | PositiveSmallIntegerField | simple: send again after N days if no reply (null = once) |
| `audience` | CharField | simple: all / trainer / pick |
| `audience_clients` | ManyToManyField | → User; simple + pick |

### Step


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `automation` | ForeignKey | → Automation; indexed |
| `order` | PositiveSmallIntegerField |  |
| `kind` | CharField | choices: wait, message, form, task |
| `config` | JSONField |  |

### AutomationRun
One client going through one automation.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `automation` | ForeignKey | → Automation; indexed |
| `client` | ForeignKey | → User; indexed |
| `status` | CharField | choices: running, waiting, finished, stopped, failed; indexed |
| `step_index` | PositiveSmallIntegerField |  |
| `next_run_at` | DateTimeField | optional; indexed |
| `dedupe_key` | CharField |  |
| `finished_at` | DateTimeField | optional |
| `last_message` | CharField |  |
| `log` | JSONField |  |

Constraints: uniq_run_once

### TrainerTask
Tasks card on the trainer dashboard (from automations or added by hand).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `assignee` | ForeignKey | → User; indexed |
| `client` | ForeignKey | → User; optional; indexed |
| `title` | CharField |  |
| `detail` | CharField |  |
| `automation_run` | ForeignKey | → AutomationRun; optional; indexed |
| `due_on` | DateField | optional |
| `done_at` | DateTimeField | optional; indexed |
| `created_by` | ForeignKey | → User; optional; indexed |

## checkins

### Form


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField |  |
| `type` | CharField | choices: onboarding, weekly, daily, survey, waiver; indexed |
| `status` | CharField | choices: draft, published, archived, client; indexed |
| `is_parq` | BooleanField |  |
| `created_by` | ForeignKey | → User; optional; indexed |
| `client` | ForeignKey | → User; optional; indexed |
| `master` | ForeignKey | → Form; optional; indexed |
| `sending` | BooleanField |  |
| `draft_questions` | JSONField | optional; builder changes to a published form, kept until Publish (D-50) |

### Question


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `form` | ForeignKey | → Form; indexed |
| `order` | PositiveSmallIntegerField |  |
| `text` | CharField |  |
| `type` | CharField | choices: short, long, number, single, multiple, dropdown, scale, yes_no, photo |
| `options` | ArrayField |  |
| `scale_labels` | ArrayField |  |
| `allow_other` | BooleanField |  |
| `suggestions` | ArrayField | Short / long answer: the coach's "Tap to add" chips |
| `allow_skip` | BooleanField | Photo question: offers "No photos this week" (default on) |
| `settings` | JSONField | Builder look/limits: number `{input, min, max, step, quick, quick_step}`, choice `{subs}`, measures `{units, required}` |
| `help_text` | CharField |  |
| `required` | BooleanField |  |
| `metric` | CharField |  |
| `profile_key` | CharField |  |
| `is_removed` | BooleanField |  |
| `copied_from` | ForeignKey | → Question; optional; indexed |

### FormRequest
A form sent to a client (by hand, or by an automation). Client profile → Forms tab.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `form` | ForeignKey | → Form; indexed |
| `client` | ForeignKey | → User; indexed |
| `sent_by` | ForeignKey | → User; optional; indexed |
| `automation_run` | ForeignKey | → AutomationRun; optional; indexed |
| `due_at` | DateTimeField | optional |
| `filled_at` | DateTimeField | optional |
| `auto_remind` | BooleanField |  |
| `reminded_at` | DateTimeField | optional |
| `schedule` | ForeignKey | → FormSchedule; optional; indexed |

### Submission
A filled form. Weekly and daily check-ins are submissions too.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `form` | ForeignKey | → Form; indexed |
| `form_type` | CharField | choices: onboarding, weekly, daily, survey, waiver; indexed |
| `client` | ForeignKey | → User; indexed |
| `request` | ForeignKey | → FormRequest; optional; indexed |
| `date` | DateField |  |
| `week_number` | PositiveSmallIntegerField | optional |
| `metrics` | JSONField |  |
| `reviewed_at` | DateTimeField | optional; indexed |
| `reviewed_by` | ForeignKey | → User; optional; indexed |
| `reply` | TextField |  |
| `edited_at` | DateTimeField | optional |

### Answer


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `submission` | ForeignKey | → Submission; indexed |
| `question` | ForeignKey | → Question; indexed |
| `value` | JSONField | optional |
| `photo` | FileField | optional |
| `private` | BooleanField |  |

### WeightLog


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField |  |
| `weight_kg` | DecimalField | 6,2 (D-105: 2 decimals so lb reads back) |
| `source` | CharField |  |
| `created_at` | DateTimeField |  |

Constraints: uniq_weight_day

### Measurement
One day's body measurements: {key: number} for the keys in MEASURES (cm, body fat in %).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField |  |
| `values` | JSONField |  |
| `created_at` | DateTimeField |  |

Constraints: uniq_measure_day

### PhotoSet


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `label` | CharField |  |
| `date` | DateField |  |
| `weight_kg` | DecimalField | optional, 6,2 (D-105) |
| `submission` | ForeignKey | → Submission; optional; indexed |

### ProgressPhoto


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `photo_set` | ForeignKey | → PhotoSet; indexed |
| `pose` | CharField | choices: front, side, back |
| `image` | FileField |  |
| `private` | BooleanField |  |
| `created_at` | DateTimeField |  |

Constraints: uniq_pose_per_set

### FormSchedule
Send a form to one client later or again and again (Client profile → Send a form → When). The beat task

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `form` | ForeignKey | → Form; indexed |
| `repeat` | CharField | choices: once, week, month |
| `weekday` | PositiveSmallIntegerField |  |
| `month_day` | PositiveSmallIntegerField |  |
| `time` | TimeField |  |
| `until` | DateField | optional |
| `channels` | JSONField |  |
| `answer_days` | PositiveSmallIntegerField |  |
| `auto_remind` | BooleanField |  |
| `next_at` | DateTimeField | optional; indexed |
| `active` | BooleanField |  |
| `created_by` | ForeignKey | → User; optional; indexed |

## clients

### ClientProfile


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | OneToOneField | → User; indexed; unique |
| `trainer` | ForeignKey | → User; optional; indexed |
| `trainer_since` | DateTimeField | optional; when the current trainer took over (approve, Add client, Change trainer) (D-47) |
| `goal` | CharField | choices: fat_loss, muscle_gain, strength, recomp, general, event |
| `height_cm` | DecimalField | optional |
| `start_weight_kg` | DecimalField | optional, 6,2 (D-105) |
| `current_weight_kg` | DecimalField | optional, 6,2 (D-105) |
| `target_weight_kg` | DecimalField | optional, 6,2 (D-105) |
| `target_date` | DateField | optional; when the client wants to reach the goal (D-46) |
| `health_notes` | TextField |  |
| `start_date` | DateField | optional |
| `package_name` | CharField |  |
| `package_ends_on` | DateField | optional |
| `onboarding` | JSONField |  |
| `onboarding_done` | JSONField |  |
| `onboarding_skipped_at` | DateTimeField | optional |
| `ask_parq` | BooleanField |  |
| `goal_detail` | CharField |  |
| `experience` | CharField |  |
| `enrolled_for` | CharField |  |
| `workout_days` | PositiveSmallIntegerField | optional |
| `workout_place` | CharField |  |
| `workout_time` | CharField |  |
| `current_exercise` | TextField |  |
| `activity_level` | CharField |  |
| `injury_areas` | JSONField |  |
| `conditions` | JSONField |  |
| `home_layout` | JSONField | Home card order from Edit home; empty = default (D-87) |
| `doctor_ok` | BooleanField | optional |
| `past_injuries` | TextField |  |
| `surgeries` | TextField |  |
| `addictions` | TextField |  |
| `digestive_issues` | TextField |  |
| `stresses` | TextField |  |
| `diet_type` | CharField |  |
| `common_foods` | TextField |  |
| `food_allergies` | CharField |  |
| `smoking` | CharField |  |
| `meal_breakfast` | TextField |  |
| `meal_mid_morning` | TextField |  |
| `meal_lunch` | TextField |  |
| `meal_pre_workout` | TextField |  |
| `meal_post_workout` | TextField |  |
| `meal_evening` | TextField |  |
| `meal_dinner` | TextField |  |
| `takes_supplements` | BooleanField | optional |
| `supplements_detail` | TextField |  |
| `supplement_brands` | TextField |  |
| `open_to_supplements` | CharField |  |
| `takes_medicines` | BooleanField | optional |
| `medicines_detail` | TextField |  |
| `onboarding_note` | TextField |  |
| `terms_agreed_at` | DateTimeField | optional |
| `measure_keys` | JSONField |  |
| `photo_every_weeks` | PositiveSmallIntegerField |  |
| `signup_source` | CharField | choices: web, android, ios, added |
| `invite_link` | ForeignKey | → InviteLink; optional; indexed |
| `invited_by` | ForeignKey | → User; optional; indexed |
| `paused_at` | DateTimeField | optional |
| `removed_at` | DateTimeField | optional; indexed |
| `adherence_7d` | PositiveSmallIntegerField | optional |
| `adherence_30d` | PositiveSmallIntegerField | optional |
| `at_risk` | BooleanField | indexed |
| `at_risk_reason` | CharField |  |
| `last_reminded_at` | DateTimeField | optional |
| `stats_updated_at` | DateTimeField | optional |

### InviteLink
<FRONTEND_URL>/join/<code> (live: twv.prowavetech.in/join/<code>) — sign-up links shared by the team.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `code` | CharField | unique |
| `trainer` | ForeignKey | → User; indexed |
| `label` | CharField |  |
| `expires_at` | DateTimeField | optional |
| `max_uses` | PositiveIntegerField | optional |
| `needs_approval` | BooleanField |  |
| `is_on` | BooleanField |  |
| `created_by` | ForeignKey | → User; optional; indexed |

### Approval
A sign-up waiting in Approvals, and its decision (History tab).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `status` | CharField | choices: waiting, approved, rejected; indexed |
| `invited_by` | ForeignKey | → User; optional; indexed |
| `signed_up_from` | CharField | choices: web, android, ios, added |
| `decided_by` | ForeignKey | → User; optional; indexed |
| `decided_at` | DateTimeField | optional; indexed |
| `assigned_trainer` | ForeignKey | → User; optional; indexed |
| `reject_reason` | CharField | choices: not_fit, has_account, fake, no_trainer, other |
| `message` | TextField |  |
| `moved_back` | BooleanField |  |

### InfoRequest
Approvals → "Ask for info".

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `approval` | ForeignKey | → Approval; indexed |
| `items` | JSONField |  |
| `channels` | JSONField |  |
| `sent_by` | ForeignKey | → User; optional; indexed |

### ClientNote
Trainer's private notes on a client. Clients never see these.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `client` | ForeignKey | → User; indexed |
| `author` | ForeignKey | → User; optional; indexed |
| `body` | TextField |  |
| `is_flag` | BooleanField |  |

## common

### IdempotencyRecord
First response to a write sent with an `Idempotency-Key` header.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `key` | CharField |  |
| `user_id` | UUIDField |  |
| `method` | CharField |  |
| `path` | CharField |  |
| `status_code` | PositiveSmallIntegerField |  |
| `body` | BinaryField |  |
| `content_type` | CharField |  |
| `created_at` | DateTimeField | indexed |

Constraints: uniq_idempotency_key

## content

### Category


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `name` | CharField | unique |
| `order` | PositiveSmallIntegerField |  |

### ContentItem


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `kind` | CharField | choices: video, article, pdf, image, link; indexed |
| `title` | CharField |  |
| `category` | ForeignKey | → Category; optional; indexed |
| `description` | CharField |  |
| `file` | FileField | optional |
| `youtube_url` | CharField |  |
| `link_url` | CharField |  |
| `cover` | FileField | optional |
| `frame` | CharField | key of the video still picked as the card picture (Edit content → Cover image); blank = first frame |
| `body` | TextField |  |
| `read_minutes` | PositiveSmallIntegerField | optional; 1–120 |
| `duration_seconds` | PositiveIntegerField | optional |
| `pages` | PositiveSmallIntegerField | optional; counted from the PDF on upload |
| `file_size` | PositiveBigIntegerField | optional |
| `resolution` | CharField | "1080p", read with ffmpeg on upload (with `duration_seconds`) |
| `share_everyone` | BooleanField |  |
| `chapters` | JSONField |  |
| `outline` | JSONField |  |
| `created_by` | ForeignKey | → User; optional; indexed |

### ContentShare


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `item` | ForeignKey | → ContentItem; indexed |
| `client` | ForeignKey | → User; indexed |
| `shared_by` | ForeignKey | → User; optional; indexed |
| `note` | CharField |  |
| `source` | CharField | choices: coach, program, meal_plan, everyone |
| `source_label` | CharField |  |
| `created_at` | DateTimeField |  |
| `hidden` | BooleanField |  |
| `expires_on` | DateField | optional |
| `reminded_at` | DateTimeField | optional |

Constraints: uniq_content_share

### ContentView
Opened / finished stats, and the client's "New" / "Done" / "Saved" pills.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `item` | ForeignKey | → ContentItem; indexed |
| `user` | ForeignKey | → User; indexed |
| `opened_at` | DateTimeField |  |
| `finished` | BooleanField |  |
| `saved` | BooleanField |  |
| `progress` | PositiveSmallIntegerField |  |

Constraints: uniq_content_view

## gym

### GymSettings
Singleton: Settings → Gym profile, Regional & defaults, Branding.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `name` | CharField |  |
| `email` | CharField |  |
| `phone` | CharField |  |
| `address` | CharField |  |
| `instagram` | CharField |  |
| `youtube` | CharField | social link (D-54) |
| `facebook` | CharField | social link (D-54) |
| `tagline` | CharField |  |
| `website` | CharField |  |
| `whatsapp` | CharField |  |
| `support_hours` | CharField |  |
| `coach_role` | CharField |  |
| `coach_intro` | CharField |  |
| `coach_stats` | JSONField |  |
| `timezone` | CharField |  |
| `language` | CharField |  |
| `default_units` | CharField | choices: metric, imperial (new clients) |
| `week_start` | CharField | choices: mon, sun (new clients) |
| `weekly_weekday` | PositiveSmallInt | default 6 (Sunday): day the weekly check-in opens (a client's own weekly schedule wins), D-133 |
| `weekly_open_time` | TimeField | default 00:00: it opens from this time on its day |
| `weekly_open_days` | PositiveSmallInt | default 2 (its day + the next), 1–3 |
| `profile_saved_at` | DateTimeField | optional; "Last saved" |
| `logo` | FileField | optional |
| `accent_color` | CharField |  |
| `theme` | CharField | choices: light, dark, system |
| `branding_applied_at` | DateTimeField | optional |
| `branding_draft` | JSONField |  |
| `updated_at` | DateTimeField |  |

### RoleMatrix
Singleton holding the trainer and client columns of the permission matrix.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `matrix` | JSONField |  |
| `updated_at` | DateTimeField |  |

### Integration
Settings → Integrations. config: whatsapp {}, email_domain {domain, local (From address before @, default hello, D-55), records, checked_at}, health {types}. WhatsApp number lives in NotificationSettings.whatsapp_number.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `kind` | CharField | choices: whatsapp, email_domain, health; unique |
| `status` | CharField | choices: not_connected, pending, connected |
| `config` | JSONField |  |
| `connected_at` | DateTimeField | optional |
| `updated_at` | DateTimeField |  |

## habits

### Habit


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField |  |
| `kind` | CharField | choices: tick, counter |
| `target` | PositiveIntegerField | optional |
| `unit` | CharField |  |
| `frequency` | CharField | choices: daily, days, times_week |
| `days` | ArrayField |  |
| `times_per_week` | PositiveSmallIntegerField | optional |
| `icon` | CharField |  |
| `why` | CharField |  |
| `created_by` | ForeignKey | → User; optional; indexed |

### HabitAssignment


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `habit` | ForeignKey | → Habit; indexed |
| `client` | ForeignKey | → User; indexed |
| `start_date` | DateField |  |
| `active` | BooleanField | indexed |
| `assigned_by` | ForeignKey | → User; optional; indexed |
| `target` | PositiveIntegerField | optional |
| `frequency` | CharField | choices: daily, days, times_week |
| `days` | ArrayField |  |
| `times_per_week` | PositiveSmallIntegerField | optional |
| `note` | CharField |  |

Constraints: uniq_habit_client

### HabitLog


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `habit` | ForeignKey | → Habit; indexed |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField |  |
| `value` | PositiveIntegerField |  |
| `done` | BooleanField |  |
| `updated_at` | DateTimeField |  |

Constraints: uniq_habit_log

### SupplementPlan


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField |  |
| `note` | CharField |  |
| `created_by` | ForeignKey | → User; optional; indexed |
| `is_master` | BooleanField | indexed |
| `master` | ForeignKey | → SupplementPlan; optional; indexed |

### SupplementItem


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `plan` | ForeignKey | → SupplementPlan; indexed |
| `name` | CharField |  |
| `dose` | CharField |  |
| `how` | CharField |  |
| `timing` | CharField | choices: breakfast, morning, pre_workout, post_workout, any, night, before_bed |
| `days` | ArrayField |  |
| `with_food` | BooleanField |  |
| `order` | PositiveSmallIntegerField |  |

### SupplementAssignment


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `plan` | ForeignKey | → SupplementPlan; indexed |
| `client` | ForeignKey | → User; indexed |
| `start_date` | DateField |  |
| `active` | BooleanField | indexed |
| `assigned_by` | ForeignKey | → User; optional; indexed |
| `custom_plan` | ForeignKey | → SupplementPlan; optional; indexed |

Constraints: uniq_supp_client

### SupplementLog


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `item` | ForeignKey | → SupplementItem; indexed |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField |  |
| `taken_at` | DateTimeField |  |

Constraints: uniq_supp_log

### SupplementStock
"11 scoops left at home" — the client's own count.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `item` | ForeignKey | → SupplementItem; indexed |
| `client` | ForeignKey | → User; indexed |
| `quantity` | PositiveIntegerField |  |
| `unit` | CharField |  |

Constraints: uniq_supp_stock

## notifications

### DeviceToken
FCM registration token of one phone or browser (web push goes through FCM too).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | ForeignKey | → User; indexed |
| `token` | CharField | unique |
| `platform` | CharField | choices: android, ios, web |
| `session` | ForeignKey | → UserSession; optional; indexed |
| `last_used_at` | DateTimeField |  |

### Notification
In-app notification (bell panel, client Notifications tab). Also the anchor for

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `recipient` | ForeignKey | → User; indexed |
| `actor` | ForeignKey | → User; optional; indexed |
| `event` | CharField | indexed |
| `title` | CharField |  |
| `body` | TextField |  |
| `data` | JSONField |  |
| `read_at` | DateTimeField | optional |
| `in_app` | BooleanField |  |

### Delivery
One send on one channel. Feeds "96% delivered · 61% opened" and lets failures retry.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `notification` | ForeignKey | → Notification; optional; indexed |
| `user` | ForeignKey | → User; indexed |
| `channel` | CharField | choices: email, push, whatsapp, in_app |
| `status` | CharField | choices: queued, sent, delivered, opened, failed, skipped; indexed |
| `template_key` | CharField |  |
| `automation_run` | ForeignKey | → AutomationRun; optional; indexed |
| `subject` | CharField |  |
| `body` | TextField |  |
| `provider_id` | CharField |  |
| `error` | TextField |  |
| `attempts` | PositiveSmallIntegerField |  |
| `scheduled_for` | DateTimeField | optional |
| `sent_at` | DateTimeField | optional |

### MessageTemplate
Emails & alerts → Client messages. One row per message, text per channel:

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `key` | SlugField | indexed; unique |
| `name` | CharField |  |
| `group` | CharField | choices: access, coaching, packages, team |
| `is_custom` | BooleanField |  |
| `channels` | JSONField |  |
| `default_channels` | JSONField |  |
| `on` | BooleanField | default true; off = the app never sends it (D-104). Access / Team always on |

### TeamAlertSetting
Emails & alerts → Team alerts. channels = {"email": true, "push": true, ...}. Read by `staff.team_alert` (D-52): owner + the client's trainer, never the person who did it.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `event` | CharField | choices: new_client, checkin_submitted, plan_updated, missed_workout; unique |
| `channels` | JSONField |  |

### NotificationSettings
Singleton: quiet hours + sender identity (Emails & alerts → Sender).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `quiet_hours_on` | BooleanField |  |
| `quiet_start` | TimeField |  |
| `quiet_end` | TimeField |  |
| `sender_name` | CharField |  |
| `reply_to_email` | CharField |  |
| `whatsapp_number` | CharField |  |
| `digest` | CharField | choices: off, daily, weekly; default off (D-52: 8 am email to owner + trainers; weekly = Mondays) |
| `updated_at` | DateTimeField |  |

### ReminderPreference
Client More → Reminders (saved as they change).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `user` | OneToOneField | → User; indexed; unique |
| `workout` | BooleanField |  |
| `meal` | BooleanField |  |
| `water` | BooleanField |  |
| `supps` | BooleanField |  |
| `habit` | BooleanField |  |
| `checkin` | BooleanField |  |
| `trainer_reply` | BooleanField |  |
| `progress` | BooleanField |  |
| `quiet_on` | BooleanField |  |
| `quiet_from` | TimeField |  |
| `quiet_to` | TimeField |  |
| `workout_time` | TimeField |  |
| `updated_at` | DateTimeField |  |

### StaffNotificationPreference
Trainer Me → Account → Notifications.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `user` | OneToOneField | → User; indexed; unique |
| `new_checkin` | BooleanField |  |
| `missed_workouts` | BooleanField |  |
| `new_client` | BooleanField |  |
| `session_changes` | BooleanField |  |
| `tasks` | BooleanField |  |
| `push` | BooleanField |  |
| `email` | BooleanField |  |

### ReminderLog
De-duplicates scheduled reminders: one row per (user, kind, ref, day).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `user` | ForeignKey | → User; indexed |
| `kind` | CharField |  |
| `ref` | CharField |  |
| `day` | DateField |  |
| `created_at` | DateTimeField |  |

Constraints: uniq_reminder_once

### GymNews
A notice from the admin to the team ("Gym news" in Trainer Me → Account → Notifications).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `author` | ForeignKey | → User; optional; indexed |
| `title` | CharField |  |
| `body` | TextField |  |
| `sent_to` | PositiveIntegerField |  |

## nutrition

### Food
Every number is stored per 100 g (ml counts as g), whatever the person typed in.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField | indexed |
| `brand` | CharField |  |
| `diet` | CharField | choices: veg, egg, nonveg, vegan; indexed |
| `group` | CharField | indexed |
| `category` | CharField | own category name when group is `other` ("Snacks"), from the import sheet or typed in the food drawer; cleared for any other group |
| `source` | CharField | choices: builtin, team, imported, client; indexed |
| `source_note` | CharField |  |
| `owner_client` | ForeignKey | → User; optional; indexed |
| `kcal` | DecimalField |  |
| `protein` | DecimalField |  |
| `carbs` | DecimalField |  |
| `fat` | DecimalField |  |
| `fibre` | DecimalField |  |
| `sodium_mg` | DecimalField | optional |
| `iron_mg` | DecimalField | optional |
| `calcium_mg` | DecimalField | optional |
| `potassium_mg` | DecimalField | optional |
| `default_unit` | ForeignKey | → FoodUnit; optional; indexed |
| `default_quantity` | DecimalField |  |
| `created_by` | ForeignKey | → User; optional; indexed |
| `swaps` | ManyToManyField | → Food |

### FoodUnit
Serving units of one food. 1 g is always implied and never stored.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `food` | ForeignKey | → Food; indexed |
| `name` | CharField |  |
| `grams` | DecimalField |  |

Constraints: uniq_food_unit_name

### MealPlan


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField |  |
| `diet` | CharField | choices: veg, egg, nonveg, vegan |
| `kcal_target` | PositiveIntegerField |  |
| `protein_g` | PositiveSmallIntegerField |  |
| `carbs_g` | PositiveSmallIntegerField |  |
| `fat_g` | PositiveSmallIntegerField |  |
| `fibre_g` | PositiveSmallIntegerField |  |
| `water_ml` | PositiveIntegerField |  |
| `status` | CharField | choices: draft, published |
| `published_at` | DateTimeField | optional |
| `has_unpublished_changes` | BooleanField |  |
| `allow_swaps` | BooleanField |  |
| `allow_search_any` | BooleanField |  |
| `allow_switch_options` | BooleanField |  |
| `allow_off_plan` | BooleanField |  |
| `is_master` | BooleanField | indexed |
| `master` | ForeignKey | → MealPlan; optional; indexed |
| `created_by` | ForeignKey | → User; optional; indexed |

### Meal


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `plan` | ForeignKey | → MealPlan; indexed |
| `name` | CharField |  |
| `time` | TimeField |  |
| `kcal_target` | PositiveIntegerField |  |
| `order` | PositiveSmallIntegerField |  |
| `weekday` | PositiveSmallIntegerField | optional |

### MealOption


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `meal` | ForeignKey | → Meal; indexed |
| `name` | CharField |  |
| `is_default` | BooleanField |  |
| `order` | PositiveSmallIntegerField |  |

### MealItem


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `option` | ForeignKey | → MealOption; indexed |
| `food` | ForeignKey | → Food; indexed |
| `quantity` | DecimalField |  |
| `unit` | ForeignKey | → FoodUnit; optional; indexed |
| `order` | PositiveSmallIntegerField |  |
| `alternatives` | JSONField | optional |
| `origin` | ForeignKey | → MealItem; optional; indexed |

### MealPlanAssignment


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `plan` | ForeignKey | → MealPlan; indexed |
| `version_note` | TextField |  |
| `custom_plan` | ForeignKey | → MealPlan; optional; indexed |
| `start_date` | DateField |  |
| `end_date` | DateField | optional |
| `status` | CharField | choices: up_next, active, ended; indexed |
| `assigned_by` | ForeignKey | → User; optional; indexed |
| `end_reason` | CharField | blank, replaced, unassigned, ended (D-44, as D-43) |
| `replaced` | ForeignKey | → MealPlanAssignment it took over from; optional (D-44) |

### MealDayState
A client's day for one planned meal: logged / skipped, today's portions and swaps.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField | indexed |
| `meal` | ForeignKey | → Meal; indexed |
| `option` | ForeignKey | → MealOption; optional; indexed |
| `status` | CharField | choices: logged, skipped |
| `portions` | JSONField |  |
| `swaps` | JSONField |  |
| `logged_at` | DateTimeField | optional |
| `photo` | FileField | optional; the first photo of the meal |
| `items` | JSONField | each planned food's state today: `{"<meal_item_id>": "eaten" \| "skipped"}`; missing = not logged yet (D-83) |

Constraints: uniq_meal_day

### MealPhoto
More photos of one logged meal (D-83). `MealDayState.photo` holds the first; these hold the rest, up to 4 in all.

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `state` | ForeignKey | → MealDayState (`more_photos`); indexed |
| `image` | FileField | `meals/extra/%Y/%m/` |
| `created_at` | DateTimeField |  |

### FoodLogEntry
Everything eaten, one row per food. Big table: always read by (client, date).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField |  |
| `logged_at` | DateTimeField |  |
| `meal_name` | CharField |  |
| `meal` | ForeignKey | → Meal; optional; indexed |
| `meal_item` | ForeignKey | → MealItem; optional; the planned food a plan entry came from (D-83) |
| `food` | ForeignKey | → Food; optional; indexed |
| `name` | CharField |  |
| `quantity` | DecimalField |  |
| `unit_name` | CharField |  |
| `grams` | DecimalField | optional |
| `kcal` | DecimalField | 3 decimals, unrounded (D-82); shown whole |
| `protein` | DecimalField | 3 decimals, unrounded (D-82); shown 1 decimal |
| `carbs` | DecimalField | 3 decimals, unrounded (D-82) |
| `fat` | DecimalField | 3 decimals, unrounded (D-82) |
| `source` | CharField | choices: plan, off_plan, quick_add |
| `swapped_from` | CharField |  |
| `reason` | CharField |  |
| `other_time` | BooleanField |  |

### WaterLog


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `client` | ForeignKey | → User; indexed |
| `date` | DateField |  |
| `ml` | PositiveIntegerField |  |
| `updated_at` | DateTimeField |  |

Constraints: uniq_water_day

### FoodImportJob


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `file` | FileField |  |
| `status` | CharField | choices: checked, imported, failed |
| `rows` | JSONField |  |
| `summary` | JSONField |  |
| `created_by` | ForeignKey | → User; optional; indexed |

## packages

### MealPlanWeek

What a meal plan assignment looked like each week (D-124), so My package can show what the coach changed that week.

| Field | Type | Notes |
|---|---|---|
| `assignment` | ForeignKey | → MealPlanAssignment (`weeks`) |
| `week` | PositiveSmallIntegerField | week of the assignment (1 = its first 7 days); unique with assignment |
| `before` | JSONField | the plan at the start of that week; null if first seen after a change |
| `data` | JSONField | the plan now / at the end of that week (meals, times, options, foods, amounts, kcal) |
| `updated_at` | DateTimeField | |

Written by the nightly `roll_plans` and after every meal plan save (reflect flush).

### ClientPackage

One package for one client (D-97): the plans it bundles, its length, dates and payment record.

| Field | Type | Notes |
|---|---|---|
| `id` | UUID |  |
| `client` | ForeignKey | → User |
| `name` | CharField | 2–80 |
| `weeks` | PositiveSmallIntegerField | 1–52 |
| `price` / `amount_paid` | DecimalField | record only |
| `paid_on` | DateField | optional, not in the future |
| `service_type` | CharField | Weight loss, Weight gain, … |
| `start_date` / `end_date` | DateField | end = start + weeks × 7 − 1 |
| `state` | CharField | draft / on / ended (status adds scheduled, ending_soon from dates) |
| `ended_reason` | CharField | completed / ended early / replaced |
| `program` / `meal_plan` / `supplement_plan` | ForeignKey | library plans it bundles (optional each) |
| `habit_ids` | JSONField | habits it gives; they replace the client's habits on the start day |
| `program_assignment` / `meal_assignment` / `supplement_assignment` | ForeignKey | what it started for the client |
| `assigned_by` | ForeignKey | → User |
| `notify` | BooleanField | "Your plan starts on …" |
| `started` / `alerts_sent` / `converted` | Boolean / JSON / Boolean | start-day work done, 15/10/5 alerts sent, made from old plans |
| `changes` | JSONField | plan changes in a running package `[{slot, label, from, to, on, by}]` (D-101, migration 0004) |
| `pending` | JSONField | plan change waiting for next Monday `{on, by, fields}` (D-101, migration 0005) |
| `note` | CharField | team only |

## scheduling

### Availability
Working hours per trainer per weekday (Availability / My working hours drawer).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `trainer` | ForeignKey | → User; indexed |
| `weekday` | PositiveSmallIntegerField |  |
| `is_working` | BooleanField |  |
| `start` | TimeField |  |
| `end` | TimeField |  |

Constraints: uniq_trainer_weekday

### Session


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `kind` | CharField | choices: one_on_one, quick_call, program_review |
| `client` | ForeignKey | → User; indexed |
| `trainer` | ForeignKey | → User; indexed |
| `title` | CharField |  |
| `start` | DateTimeField | indexed |
| `end` | DateTimeField |  |
| `is_call` | BooleanField |  |
| `place` | CharField |  |
| `call_link` | CharField |  |
| `note` | CharField |  |
| `status` | CharField | choices: booked, done, missed, cancelled; indexed |
| `booked_by` | ForeignKey | → User; optional; indexed |
| `reminder_sent_at` | DateTimeField | optional |

Constraints: session_end_after_start

## trainers

### TrainerProfile
A trainer (Vimal, the owner, also has one so he can coach his own clients).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `user` | OneToOneField | → User; indexed; unique |
| `speciality` | ArrayField |  |
| `max_clients` | PositiveSmallIntegerField |  |
| `bio` | TextField |  |
| `experience_since` | PositiveSmallIntegerField | optional |
| `mode` | CharField | choices: gym, online, gym_online |
| `languages` | ArrayField |  |
| `works_best_with` | CharField |  |
| `instagram` | CharField |  |
| `youtube` | CharField |  |
| `page_link` | CharField |  |
| `website` | CharField |  |
| `joining_date` | DateField |  |
| `access_mode` | CharField | choices: assigned, all, custom |
| `permissions` | JSONField |  |
| `visibility` | JSONField |  |
| `is_owner` | BooleanField |  |
| `notify` | JSONField |  |

### TrainerDocument


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `trainer` | ForeignKey | → TrainerProfile; indexed |
| `kind` | CharField | choices: certificate, id_proof, contract |
| `name` | CharField |  |
| `issuer` | CharField |  |
| `issued_on` | DateField | optional |
| `expires_on` | DateField | optional |
| `visibility` | CharField | choices: admins, admins_clients |
| `remind_before_expiry` | BooleanField |  |
| `file` | FileField |  |
| `verified_at` | DateTimeField | optional |
| `verified_by` | ForeignKey | → User; optional; indexed |
| `signed` | BooleanField |  |

### AccessRequest
Trainer Me → "Ask for more access".

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `trainer` | ForeignKey | → TrainerProfile; indexed |
| `permissions` | ArrayField |  |
| `reason` | TextField |  |
| `status` | CharField | choices: open, approved, declined; indexed |
| `decided_by` | ForeignKey | → User; optional; indexed |
| `decided_at` | DateTimeField | optional |

## training

### Exercise


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField | indexed |
| `muscle_group` | CharField | choices: chest, back, legs, shoulders, arms, core, cardio; indexed |
| `primary_muscle` | CharField |  |
| `also_works` | JSONField |  |
| `equipment` | CharField | choices: barbell, dumbbell, cable, machine, bodyweight, kettlebell, band, other; indexed |
| `level` | CharField | choices: beginner, intermediate, advanced; indexed |
| `is_builtin` | BooleanField | indexed |
| `video` | ForeignKey | → ContentItem; optional; indexed |
| `youtube_url` | CharField |  |
| `cover_at_seconds` | PositiveIntegerField |  |
| `cover_frame` | CharField | key of the chosen video still (D-42); blank |
| `how_to` | ArrayField |  |
| `form_cues` | ArrayField |  |
| `log_type` | CharField | choices: weight_reps, bodyweight_reps, time, distance |
| `default_sets` | PositiveSmallIntegerField |  |
| `default_reps` | CharField |  |
| `default_rest_seconds` | PositiveSmallIntegerField |  |
| `default_rpe` | PositiveSmallIntegerField | optional |
| `default_tempo` | CharField |  |
| `duplicated_from` | ForeignKey | → Exercise; optional; indexed |
| `created_by` | ForeignKey | → User; optional; indexed |

### Program
Master plan (is_master) or one client's custom copy (master points at the original).

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `deleted_at` | DateTimeField | optional; indexed |
| `name` | CharField |  |
| `goal_line` | CharField |  |
| `weeks` | PositiveSmallIntegerField |  |
| `days_per_week` | PositiveSmallIntegerField |  |
| `level` | CharField | choices: beginner, intermediate, advanced, any; indexed |
| `archived_at` | DateTimeField | optional; indexed |
| `is_master` | BooleanField | indexed |
| `master` | ForeignKey | → Program; optional; indexed |
| `created_by` | ForeignKey | → User; optional; indexed |

### ProgramWeek


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `program` | ForeignKey | → Program; indexed |
| `number` | PositiveSmallIntegerField |  |

Constraints: uniq_program_week

### ProgramDay


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `week` | ForeignKey | → ProgramWeek; indexed |
| `weekday` | PositiveSmallIntegerField |  |
| `name` | CharField |  |
| `is_rest` | BooleanField |  |
| `rest_note` | CharField |  |

Constraints: uniq_week_weekday

### ProgramExercise


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `day` | ForeignKey | → ProgramDay; indexed |
| `exercise` | ForeignKey | → Exercise; indexed |
| `order` | PositiveSmallIntegerField |  |
| `superset_group` | CharField |  |
| `circuit` | JSONField | `{key, name, rounds, rest_exercises, rest_rounds}` or `{}`: the circuit this exercise is in (D-100); same object on every exercise of it, `sets` = rounds, no superset |
| `sets` | PositiveSmallIntegerField |  |
| `reps` | CharField |  |
| `rpe` | PositiveSmallIntegerField | optional |
| `rest_seconds` | PositiveSmallIntegerField | up to 300 |
| `rest_warmup_seconds` | PositiveSmallIntegerField | optional; null = rest_seconds (G47) |
| `rest_drop_seconds` | PositiveSmallIntegerField | optional; null = rest_seconds (G47) |
| `rest_locked` | BooleanField | client cannot change rest (G47) |
| `set_rests` | JSONField | `[{"set", "rest", "extra", "extra_label"}]`: one set's own rest (null = by set type) and an extra timer after it, each up to 300 s (M75) |
| `tempo` | CharField |  |
| `target_weight_kg` | DecimalField | optional |
| `bpm_min` / `bpm_max` | PositiveSmallIntegerField | optional, 30–250; cardio target heart rate (F42) |
| `note` | CharField |  |
| `override` | JSONField |  |
| `alternatives` | JSONField | up to 4 Exercise ids the client may do instead (Skip → "Do X instead"); not itself, no repeats (D-96) |

### DaySwap

One-time swap of two days of one Mon–Sun week for one client (D-96). The plan stays the same. The coach can set one for a later week, up to 8 weeks ahead (D-118).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `client` | ForeignKey | → User; indexed |
| `first` / `second` | DateField | first < second, same week; unique per client each |
| `first_name` / `second_name` | CharField | what each day was before the swap (for the log) |
| `by` | ForeignKey | → User; who swapped (a client can't undo a coach's swap) |
| `created_at` | DateTimeField |  |

### ProgramAssignment


| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `program` | ForeignKey | → Program; indexed |
| `custom_program` | ForeignKey | → Program; optional; indexed |
| `start_date` | DateField |  |
| `end_date` | DateField | optional |
| `status` | CharField | choices: up_next, active, ended; indexed |
| `assigned_by` | ForeignKey | → User; optional; indexed |
| `end_reason` | CharField | blank, replaced, unassigned, ended (D-43) |
| `replaced` | ForeignKey | → ProgramAssignment it took over from; optional (D-43) |

### WorkoutLog
One workout the client did (or is doing) — the logger screen.

| Field | Type | Notes |
|---|---|---|
| `id` | UUIDField |  |
| `created_at` | DateTimeField | indexed |
| `updated_at` | DateTimeField |  |
| `client` | ForeignKey | → User; indexed |
| `assignment` | ForeignKey | → ProgramAssignment; optional; indexed |
| `program_day` | ForeignKey | → ProgramDay; optional; indexed |
| `name` | CharField |  |
| `date` | DateField | indexed; the day it was really done |
| `for_date` | DateField | optional; indexed. D-113 catch-up: the earlier planned day of this week this workout covers (counts done there) |
| `part_of` | FK WorkoutLog, null (`parts`) | D-129: the remaining exercises of that finished workout, logged later on their own day (`for_date` = its planned day); not a workout of the day it was done on |
| `status` | CharField | choices: in_progress, completed, discarded; indexed |
| `started_at` | DateTimeField |  |
| `finished_at` | DateTimeField | optional |
| `duration_seconds` | PositiveIntegerField |  |
| `time_breakdown` | JSONField |  |
| `effort` | PositiveSmallIntegerField | optional |
| `note` | TextField |  |
| `sets_done` | PositiveSmallIntegerField |  |
| `sets_planned` | PositiveSmallIntegerField |  |
| `auto_saved` | BooleanField |  |
| `paused_at` | DateTimeField | optional |
| `reopened_at` | DateTimeField | optional |
| `order` | JSONField | exercise ids in the order the client set in the logger (D-103); empty = plan order |

### WorkoutEdit

One save of "Edit workout" on a finished workout (tracker H51-H56). The workout keeps the new values; this row keeps the workout as it was before.

| Field | Type | Notes |
|---|---|---|
| `workout` | ForeignKey | → WorkoutLog; related_name `edits`; indexed |
| `number` | PositiveSmallIntegerField | 1 = first edit; unique per workout |
| `edited_at` | DateTimeField | auto |
| `by` | ForeignKey | → User; optional |
| `before` | JSONField | the workout before this edit (times and every set) |
| `changes` | JSONField | words for the coach: "Start and end time", "Bench Press: 3 → 4 sets" |

### SetLog


| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `workout` | ForeignKey | → WorkoutLog; indexed |
| `program_exercise` | ForeignKey | → ProgramExercise; optional; indexed |
| `exercise` | ForeignKey | → Exercise; indexed |
| `set_number` | PositiveSmallIntegerField |  |
| `weight_kg` | DecimalField | optional |
| `reps` | PositiveSmallIntegerField | optional |
| `seconds` | PositiveIntegerField | optional |
| `distance_km` | DecimalField | optional |
| `client_key` | CharField |  |
| `is_bodyweight` | BooleanField |  |
| `is_warmup` | BooleanField |  |
| `done` | BooleanField |  |
| `done_at` | DateTimeField | optional |
| `is_pr` | BooleanField |  |

### FormVideo

A short video the client films of one set so the coach can check the form (D-46).

| Field | Type | Notes |
|---|---|---|
| `id` | BigAutoField |  |
| `workout` | ForeignKey | → WorkoutLog; related_name `form_videos`; indexed |
| `exercise` | ForeignKey | → Exercise; indexed |
| `set_number` | PositiveSmallIntegerField |  |
| `file` | FileField | `form_videos/`; mp4 / mov / m4v / webm, up to 100 MB |
| `file_size` | PositiveBigIntegerField |  |
| `duration_seconds` | PositiveIntegerField | optional; from ffprobe |
| `note` | CharField |  |
| `created_at` | DateTimeField |  |
