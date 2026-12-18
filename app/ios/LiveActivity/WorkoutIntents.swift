// Shared by the app (Runner) and the widget extension (WorkoutLive): add this file to BOTH targets.
// Buttons on the Live Activity that work without opening the app (iOS 17+): Complete set, rest Pause / Resume,
// Skip rest timer, +30 sec. A LiveActivityIntent runs in the app's own process (iOS wakes the app if needed), where
// LiveActionInbox hands the button to Flutter (LiveActivityPlugin.swift). In the extension LiveActionInbox is the
// empty stub in LiveActionInboxStub.swift.
import AppIntents
import Foundation

@available(iOS 17.0, *)
struct WorkoutLiveAction: LiveActivityIntent {
  static var title: LocalizedStringResource = "Workout button"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Action")
  var action: String

  init() {}

  init(action: String) {
    self.action = action
  }

  func perform() async throws -> some IntentResult {
    await LiveActionInbox.send(action)
    return .result()
  }
}
