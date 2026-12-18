// Shared by the app (Runner) and the widget extension (WorkoutLive): add this file to BOTH targets.
// What the workout Live Activity shows (tracker AJ 1). The Flutter side fills it in lib/core/live/ios_live.dart,
// with the same text as the Android ongoing notification.
import ActivityKit
import Foundation

@available(iOS 16.1, *)
struct WorkoutAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// "workout" (between sets, workout clock) or "rest" (count down to the next set).
    var kind: String
    /// Exercise name, "Next: Squat" while resting, or "Workout finished".
    var title: String
    /// "60 kg × 5 (2 of 5)", "Rest · 1:30 left", ...
    var body: String
    /// Base of the workout clock (pauses already taken out).
    var startedAt: Date?
    /// When the rest ends.
    var endsAt: Date?
    /// Rest length and seconds left (for the bar, and the text while paused).
    var total: Int
    var left: Int
    var paused: Bool
    /// Workout clock in seconds, shown as plain text while the workout is paused.
    var elapsed: Int
    /// Buttons, same ids as Android: complete_set, open, finish, back, rest_pause, rest_skip, rest_add.
    var actions: [String]
    /// The gym's brand colour, "#2563EB" (admin Settings → Branding).
    var brand: String
  }
}

/// Links on the activity: a tap anywhere opens the logger, Open / Finish workout / Return to workout open the app.
enum WorkoutLink {
  static let scheme = "twvlive"
  static func url(_ action: String) -> URL { URL(string: "\(scheme)://action/\(action)")! }
}
