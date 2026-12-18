// Widget extension (WorkoutLive) ONLY. Entry point of the extension: today it holds just the workout Live
// Activity; the iPhone home-screen widget (tracker AJ 3) will be added to this bundle later.
import SwiftUI
import WidgetKit

@main
struct WorkoutLiveBundle: WidgetBundle {
  var body: some Widget {
    if #available(iOS 16.2, *) {
      WorkoutLiveActivity()
    }
  }
}
