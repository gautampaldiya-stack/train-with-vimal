// Widget extension (WorkoutLive) ONLY. Entry point of the extension: the workout Live Activity (D-123) and the
// iPhone home-screen widgets Today, Water, Workout, Food (D-125, TwvWidgets.swift).
import SwiftUI
import WidgetKit

@main
struct WorkoutLiveBundle: WidgetBundle {
  var body: some Widget {
    TodayWidget()
    WaterWidget()
    WorkoutWidget()
    FoodWidget()
    if #available(iOS 16.2, *) {
      WorkoutLiveActivity()
    }
  }
}
