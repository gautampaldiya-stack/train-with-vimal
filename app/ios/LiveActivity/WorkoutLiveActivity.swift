// Widget extension (WorkoutLive) ONLY. The look of the workout Live Activity (tracker AJ 1): lock screen banner and
// Dynamic Island. Same text as the Android ongoing notification: exercise, set line, workout clock, rest count down
// with a bar, and its buttons. The clocks run on the iPhone (Text timers), so nothing has to update every second.
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 16.2, *)
struct WorkoutLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutAttributes.self) { ctx in
      LockScreenView(s: ctx.state)
        .activitySystemActionForegroundColor(Color(hex: ctx.state.brand))
        .widgetURL(WorkoutLink.url("tap"))
    } dynamicIsland: { ctx in
      let s = ctx.state
      let brand = Color(hex: s.brand)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: s.kind == "rest" ? "timer" : "figure.strengthtraining.traditional")
            .font(.title2)
            .foregroundStyle(brand)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          ClockText(s: s)
            .font(.title3.monospacedDigit().weight(.semibold))
            .foregroundStyle(s.kind == "rest" ? brand : .white)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.center) {
          Text(s.title).font(.headline).lineLimit(1)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 8) {
            Text(s.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            if s.kind == "rest" { RestBar(s: s, brand: brand) }
            Buttons(s: s, brand: brand)
          }
        }
      } compactLeading: {
        Image(systemName: s.kind == "rest" ? "timer" : "figure.strengthtraining.traditional")
          .foregroundStyle(brand)
      } compactTrailing: {
        ClockText(s: s)
          .font(.caption.monospacedDigit().weight(.semibold))
          .frame(maxWidth: 52)
          .foregroundStyle(s.kind == "rest" ? brand : .white)
      } minimal: {
        Image(systemName: s.kind == "rest" ? "timer" : "figure.strengthtraining.traditional")
          .foregroundStyle(brand)
      }
      .widgetURL(WorkoutLink.url("tap"))
      .keylineTint(brand)
    }
  }
}

@available(iOS 16.2, *)
private struct LockScreenView: View {
  let s: WorkoutAttributes.ContentState

  var body: some View {
    let brand = Color(hex: s.brand)
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(systemName: s.kind == "rest" ? "timer" : "figure.strengthtraining.traditional")
          .foregroundStyle(brand)
        Text(s.title).font(.headline).lineLimit(1)
        Spacer(minLength: 8)
        ClockText(s: s)
          .font(.title3.monospacedDigit().weight(.semibold))
          .foregroundStyle(s.kind == "rest" ? brand : .primary)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 90, alignment: .trailing)
      }
      Text(s.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
      if s.kind == "rest" { RestBar(s: s, brand: brand) }
      Buttons(s: s, brand: brand)
    }
    .padding(16)
  }
}

/// Workout clock counting up, or the rest counting down. While paused: the frozen time as plain text.
@available(iOS 16.2, *)
private struct ClockText: View {
  let s: WorkoutAttributes.ContentState

  var body: some View {
    if s.kind == "rest", let end = s.endsAt {
      if s.paused || end <= Date() {
        Text(clock(s.paused ? s.left : 0))
      } else {
        Text(timerInterval: Date()...end, countsDown: true)
      }
    } else if let start = s.startedAt {
      if s.paused {
        Text(clock(s.elapsed))
      } else {
        Text(start, style: .timer)
      }
    } else {
      Text("")
    }
  }
}

@available(iOS 16.2, *)
private struct RestBar: View {
  let s: WorkoutAttributes.ContentState
  let brand: Color

  var body: some View {
    if let end = s.endsAt, !s.paused, s.total > 0, end > Date() {
      ProgressView(timerInterval: end.addingTimeInterval(-Double(s.total))...end, countsDown: true) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .tint(brand)
    } else {
      ProgressView(value: Double(max(0, s.total - s.left)), total: Double(max(1, s.total)))
        .tint(brand)
    }
  }
}

/// The notification's buttons. iOS 17+: Complete set and the rest buttons work from the lock screen; Open /
/// Finish workout / Return to workout open the app. iOS 16: no buttons, a tap opens the logger.
@available(iOS 16.2, *)
private struct Buttons: View {
  let s: WorkoutAttributes.ContentState
  let brand: Color

  var body: some View {
    if #available(iOS 17.0, *) {
      if !s.actions.isEmpty {
        HStack(spacing: 8) {
          ForEach(s.actions, id: \.self) { a in
            if WorkoutButtons.opensApp.contains(a) {
              Link(destination: WorkoutLink.url(a)) { label(a) }
            } else {
              Button(intent: WorkoutLiveAction(action: a)) { label(a) }
                .buttonStyle(.plain)
            }
          }
        }
      }
    }
  }

  private func label(_ a: String) -> some View {
    let main = a == s.actions.first
    return Text(WorkoutButtons.label(a, paused: s.paused))
      .font(.subheadline.weight(.semibold))
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 9)
      .foregroundStyle(main ? Color.white : brand)
      .background(main ? brand : brand.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
  }
}

enum WorkoutButtons {
  /// These bring the app to the front (like Android's showsUserInterface).
  static let opensApp: Set<String> = ["open", "finish", "back"]

  /// Same labels as the Android notification (live_notice_io.dart).
  static func label(_ a: String, paused: Bool) -> String {
    switch a {
    case "complete_set": return "Complete set"
    case "open": return "Open"
    case "finish": return "Finish workout"
    case "back": return "Return to workout"
    case "rest_pause": return paused ? "Resume" : "Pause"
    case "rest_skip": return "Skip rest timer"
    case "rest_add": return "+30 sec"
    default: return a
    }
  }
}

/// 75 → "1:15", 3725 → "1:02:05".
private func clock(_ seconds: Int) -> String {
  let t = max(0, seconds)
  let h = t / 3600, m = (t % 3600) / 60, s = t % 60
  return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

extension Color {
  /// "#2563EB" → the brand colour; anything else → the default blue.
  init(hex: String) {
    var v: UInt64 = 0x2563EB
    let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    if h.count == 6, let n = UInt64(h, radix: 16) { v = n }
    self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
  }
}
