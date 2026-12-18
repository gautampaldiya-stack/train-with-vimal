# D-123 · iPhone workout Live Activity (tracker AJ 1)

**Date:** 2026-12-18 · **Asked by:** Probid ("hum ye ios live activity ka karenge abhi aaj")

## What
While a workout runs, the iPhone shows a Live Activity on the lock screen and in the Dynamic Island (iPhone 14 Pro
and newer; other iPhones: lock screen only). It is the iPhone version of the Android ongoing notification (F34) and
shows the same things with the same text:

- Between sets: exercise name, set line "60 kg × 5 (2 of 5)", workout clock counting up, **Complete set**.
- Empty value: "Add values to mark as complete" + **Open**. Earlier exercise left: **Open**.
- All sets ticked: "Workout finished" + **Finish workout** / **Return to workout**.
- Resting: "Next: Squat", count down + bar, **Pause / Resume**, **Skip rest timer**, **+30 sec**.
- Tap anywhere: the app opens on the logger. Finish / Cancel / sign out: the activity goes away.
- Colours: the gym's brand colour (Settings → Branding) for the icon, timer, bar and buttons.

Buttons need iOS 17+. iOS 16.2–16.x: the activity shows, no buttons, a tap opens the logger. Below iOS 16.2
(the app still supports iOS 15): nothing, the app works as before.

## How
- Flutter: `LiveNotice.workout / rest / clear` (lib/core/live/live_notice_io.dart) go to `IosLive`
  (lib/core/live/ios_live.dart) on iPhone, channel `twv/live_activity` (`show`, `end`, `ready`; native → Flutter
  `action`). Same rule as Android: only a real change is sent (exercise, set, rest, pause), not every second.
- Clocks run on the iPhone itself (`Text(timerInterval:)`, `Text(date, style: .timer)`), so **no push / APNs** is
  needed. A paused clock is plain text.
- Native app side: `ios/Runner/LiveActivityPlugin.swift` (ActivityKit start / update / end, links
  `twvlive://action/<id>` through the Flutter scene delegate). Registered in `AppDelegate.swift`.
- Buttons: `WorkoutLiveAction` (`LiveActivityIntent`, `ios/LiveActivity/WorkoutIntents.swift`) runs in the app's
  process; iOS wakes the app if needed. A press before Flutter is ready waits until Flutter says `ready`. The intent
  waits up to 2 s for the new text, so the lock screen shows the next set at once.
- Look: widget extension **WorkoutLive**, files in `ios/LiveActivity/` (`WorkoutLiveBundle.swift`,
  `WorkoutLiveActivity.swift`, `LiveActionInboxStub.swift`). `WorkoutAttributes.swift` + `WorkoutIntents.swift`
  are in both targets.
- Runner: `NSSupportsLiveActivities`, URL scheme `twvlive`, `-weak_framework ActivityKit / AppIntents` (iOS 15
  phones still open the app). These were added to project.pbxproj by hand (never opened in Xcode yet).

## Not done here (cloud has no Mac)
The widget extension **target** is not in project.pbxproj yet: it is made once in Xcode (steps below). Nothing was
built or run on iOS yet. Tests: `test/ios_live_test.dart` (Flutter side), `flutter analyze` clean.

## Mac steps (once)
Needs: Mac with Xcode 16 or newer, Flutter 3.47.7, iPhone with iOS 17+ on a cable. A free Apple ID is enough for
your own iPhone (7-day signing); a paid account only for TestFlight / App Store / push.

1. `git pull` on `working`, then in `app/`: `flutter pub get` and `flutter build ios --debug --no-codesign`
   (makes the Flutter files Xcode needs). Open `app/ios/Runner.xcworkspace` in Xcode.
2. Xcode → Settings → Accounts → add your Apple ID. Click **Runner** (blue icon) → target **Runner** → Signing &
   Capabilities → Team = your (Personal) Team. If the bundle id `com.trainwithvimal.app` is taken on a free team,
   change it only on your Mac for the test (do not commit that).
3. File → New → Target → **Widget Extension** → Next. Product Name **WorkoutLive**. Tick **Include Live Activity**,
   untick Include Control and Include Configuration App Intent. Team = same. Finish. If asked "Activate scheme",
   click **Don't Activate**.
4. In the new **WorkoutLive** folder Xcode made, select its .swift files (WorkoutLive.swift,
   WorkoutLiveBundle.swift, WorkoutLiveLiveActivity.swift, any AppIntent / Control file) → right click → Delete →
   **Move to Trash**. Keep its Info.plist and Assets.
5. Right click the **WorkoutLive** folder → Add Files to "Runner"… → open `ios/LiveActivity/` → select
   `WorkoutLiveBundle.swift`, `WorkoutLiveActivity.swift`, `LiveActionInboxStub.swift` → untick "Copy items if
   needed" → Targets: tick **WorkoutLive only** → Add.
6. In the left list open `LiveActivity` → click `WorkoutAttributes.swift` → right panel (File inspector) → Target
   Membership: tick **WorkoutLive** too (Runner stays ticked). Same for `WorkoutIntents.swift`.
7. Target **WorkoutLive** → General → Minimum Deployments = **iOS 16.2**. Signing & Capabilities → same Team.
8. Select scheme **Runner**, your iPhone, press Run (▶). On the iPhone: Settings → General → VPN & Device Management
   → trust your Apple ID the first time.
9. Test: start a workout → lock the phone → see the activity; press Complete set, rest Pause / Skip / +30 sec, tap it
   (logger opens), Finish (it goes away). Tell Claude what you see; the pbxproj change from step 3–7 gets
   committed (Claude checks the diff first).
