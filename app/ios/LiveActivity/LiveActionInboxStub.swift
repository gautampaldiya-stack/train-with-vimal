// Widget extension (WorkoutLive) ONLY, never the Runner target: the extension never runs the button itself
// (LiveActivityIntent runs in the app), it only needs the name to compile. The real one is in
// Runner/LiveActivityPlugin.swift.
import Foundation

enum LiveActionInbox {
  static func send(_ action: String) async {}
}
