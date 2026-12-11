# D-111 · Store readiness: permissions, signing, account deletion for every role, native feel

**Date:** 2026-12-06 · **Asked by:** Probid ("check karo store rules, design, interactions… jo abhi kar sakte ho karo").
Full check: https://claude.ai/artifact/QUwGkGsjoaVMM2wGKsFS1V

## Android
- `READ_MEDIA_IMAGES` is gone from the manifest (Play photo policy: an app that picks a photo now and then must use
  the system photo picker). `image_picker` opens the picker on Android 13+; the Permissions page's Photos step is
  "allowed" on Android without asking, like on the web. Android 12 and older keep `READ_EXTERNAL_STORAGE`.
- Release signing: `android/key.properties` (not in git; `storeFile`, `storePassword`, `keyAlias`, `keyPassword`)
  names the upload keystore. Without the file the release build is signed with the debug key (phone test only).
- `android:enableOnBackInvokedCallback="true"`: Android's predictive back gesture.
- Still to do in Play Console (not code): foreground service (`specialUse`, workout timer) declaration with a
  video, Data safety, Health apps declaration, content rating, demo logins.

## Account deletion
- Public page `/legal/delete-account` (no login): how to delete in the app, how without it (the gym's email),
  what is deleted, what is kept. This is the web address both stores ask for.
- Trainer: My profile → Account → **Ask to delete my account** (confirm) / **Cancel my request**.
  `POST auth/account/delete/` now also takes a trainer: sets `deletion_requested_at`, Activity log, the owner gets
  "<name> asked to delete their account" (bell + push, route `/trainers`). No job deletes a trainer: the owner moves
  their clients and removes them from Trainers. Response `grace_days: null`.
- Owner (admin): 403 `not_allowed`; that account is the gym.

## iOS (files only, no build yet)
- Info.plist: `ITSAppUsesNonExemptEncryption = false`; iPhone is portrait only (the app locks portrait).
- iPhone: a page opened over another is a `CupertinoPage`, so the left-edge swipe goes back. Tabs, Android and the
  web keep the app's own slide.
- Not done: push entitlement / APNs, `GoogleService-Info.plist`, `PrivacyInfo.xcprivacy` (needs Xcode), iPad
  decision, Live Activity.

## Native feel
- The phone's text size is followed up to 1.3x (`MediaQuery.withClampedTextScaling` in `TwvApp`).
- Haptic tick on every `AppToggle` and on a phone tab change.
- About → licences: "Exercise pictures · © Gym visual".
- Not done: themed (monochrome) Android icon (needs artwork), keyboard types on every field, min age at signup
  (waiting for Probid: 18+?).

## Tests
`tests/test_account_deletion_d108.py::test_trainer_asks_the_owner_and_the_owner_account_cannot`.
Not tested on a phone: the Android back gesture, the photo picker without the permission, haptics, the iPhone swipe.

## 11 Dec: the rest (Probid: "pura karo", iPad and iPhone both, iOS test later, Android first)
- Sign-up: the agree line reads "I am 18 or older and agree to the Terms of use and Privacy policy"
  (`minSignupAge` in `auth/account_widgets.dart`, one place). Default Terms: "You must be 18 or older to have an
  account." Probid asked 16+ or 18+; recommended 18 (stores and India's DPDP Act treat under 18 as a child who needs
  a parent's consent). Waiting for his final word; change the constant and the Terms line if he picks 16.
- iPad: nothing to change. Phones are locked upright in `main.dart`, tablets (shortest side 600+) turn; Info.plist
  keeps all four orientations for iPad.
- Android themed icon: `drawable/ic_launcher_monochrome.xml` (the TWV letters from `assets/logo.svg`, inside the
  66 dp safe zone) as the `<monochrome>` layer of the adaptive icon.
- Keyboard: a field that only takes digits but names no keyboard type opens the number pad (`keyboardFor` in
  `core/util/input_rules.dart`, used by `AppTextField`). Most fields already named their keyboard.
- iOS: `Runner/PrivacyInfo.xcprivacy` (no tracking; name, email, phone, health, fitness, photos, other content,
  user id, device id, all for app functionality; UserDefaults CA92.1) added to the Runner target;
  `UIBackgroundModes = remote-notification`; `Runner/Runner.entitlements` (aps-environment) is in the folder but
  NOT wired into the project, because a free Apple ID cannot sign with it.
- Still needs the Apple account + Mac: APNs key, `GoogleService-Info.plist`, switching the entitlement on, Live
  Activity, and the first iOS build itself (the pbxproj edit was made by hand and has not been opened in Xcode).
