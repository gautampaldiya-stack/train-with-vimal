"""Privacy policy and Terms of use (Probid 5 Dec): one page each in the app, the admin edits the text in
Settings → Legal pages. Plain text: a line starting with "## " is a heading, a blank line starts a new paragraph,
a line starting with "- " is a bullet."""

KINDS = {"privacy": "Privacy policy", "terms": "Terms of use"}
MAX_CHARS = 50_000

DEFAULT_PRIVACY = """## Your data, your control
We keep only the data coaching needs: your profile, workouts, meals, check-ins, habits and progress.

## Who sees it
- You and your coach see your logs, check-ins and progress photos.
- The gym owner can see every client to run the gym.
- We never sell your data or show it to anyone else.

## Progress photos stay private
Only you and your coach see them. You choose if a photo may be shared, in Privacy & security.

## Notifications
We send reminders and messages from your coach by push and email. You can turn them off in Notifications.

## Leaving
You can download your data or delete your account any time from Privacy & security. A deleted account and its
data are removed after 14 days."""

DEFAULT_TERMS = """## Coaching, not medical care
Your coach gives training and food advice. See a doctor for any medical problem.

## Health waiver
You confirm that you are fit to exercise and will tell your coach about any injury or pain.

## Your account
- You must be 18 or older to have an account.
- Keep your password safe. One account per person.
- Log honestly: your plan is built on what you log.

## Payments
Packages and their payments are agreed with the gym. The app keeps a record only.

## Changes
We may update these terms. The date at the top shows the last change."""
