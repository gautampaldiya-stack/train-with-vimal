// The workout Live Activity's native side (tracker AJ 1). Flutter (lib/core/live/ios_live.dart) calls
// show / end on the "twv/live_activity" channel with the same text as the Android ongoing notification; this
// starts, updates or ends the ActivityKit activity. The look is in ios/LiveActivity/WorkoutLiveActivity.swift
// (widget extension WorkoutLive). Buttons come back to Flutter as "action" calls with the Android ids.
import ActivityKit
import Flutter
import UIKit

/// A button on the Live Activity (WorkoutIntents.swift runs it in this process). If Flutter is not ready yet (iOS
/// woke a closed app for the button) it waits in [LiveActivityPlugin.pending] until Flutter says "ready".
enum LiveActionInbox {
  static func send(_ action: String) async {
    let mark = await MainActor.run { () -> Int in
      LiveActivityPlugin.deliver(action)
      return LiveActivityPlugin.updates
    }
    // iOS may freeze the app as soon as the button returns: give Flutter up to 2 s to tick the set and send the
    // new activity text, so the lock screen shows the next set right away.
    for _ in 0..<20 {
      let now = await MainActor.run { LiveActivityPlugin.updates }
      if now != mark { break }
      try? await Task.sleep(nanoseconds: 100_000_000)
    }
  }
}

class LiveActivityPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private static var shared: LiveActivityPlugin?
  static var pending: [String] = []
  static var updates = 0

  private let channel: FlutterMethodChannel
  private var ready = false

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "twv/live_activity", binaryMessenger: registrar.messenger())
    let p = LiveActivityPlugin(channel: ch)
    registrar.addMethodCallDelegate(p, channel: ch)
    registrar.addSceneDelegate(p)
    shared = p
  }

  /// Hands a button id ("complete_set", "rest_skip", "tap", ...) to Flutter, or keeps it until Flutter is ready.
  static func deliver(_ action: String) {
    if let p = shared, p.ready {
      p.channel.invokeMethod("action", arguments: action)
    } else {
      pending.append(action)
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "ready":
      ready = true
      let waiting = Self.pending
      Self.pending = []
      for a in waiting { channel.invokeMethod("action", arguments: a) }
      result(nil)
    case "show":
      if #available(iOS 16.2, *) { show(call.arguments as? [String: Any] ?? [:]) }
      result(nil)
    case "end":
      if #available(iOS 16.2, *) { end() }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Links on the activity (twvlive://action/<id>): a tap opens the logger, Open / Finish / Return

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    var done = false
    for c in URLContexts where open(c.url) { done = true }
    return done
  }

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?) -> Bool {
    var done = false
    for c in connectionOptions?.urlContexts ?? [] where open(c.url) { done = true }
    return done
  }

  private func open(_ url: URL) -> Bool {
    guard url.scheme == "twvlive", url.host == "action" else { return false }
    let a = url.lastPathComponent
    if !a.isEmpty { Self.deliver(a) }
    return true
  }

  // MARK: - ActivityKit

  @available(iOS 16.2, *)
  private func show(_ a: [String: Any]) {
    func date(_ k: String) -> Date? {
      guard let ms = a[k] as? NSNumber else { return nil }
      return Date(timeIntervalSince1970: ms.doubleValue / 1000)
    }
    let state = WorkoutAttributes.ContentState(
      kind: a["kind"] as? String ?? "workout",
      title: a["title"] as? String ?? "",
      body: a["body"] as? String ?? "",
      startedAt: date("startedAt"),
      endsAt: date("endsAt"),
      total: (a["total"] as? NSNumber)?.intValue ?? 0,
      left: (a["left"] as? NSNumber)?.intValue ?? 0,
      paused: a["paused"] as? Bool ?? false,
      elapsed: (a["elapsed"] as? NSNumber)?.intValue ?? 0,
      actions: a["actions"] as? [String] ?? [],
      brand: a["brand"] as? String ?? "#2563EB"
    )
    let content = ActivityContent(state: state, staleDate: nil)
    Self.updates += 1
    let running = Activity<WorkoutAttributes>.activities
    if let act = running.first {
      Task { await act.update(content) }
      // only one workout at a time: an old one left from a crash goes
      for old in running.dropFirst() { Task { await old.end(nil, dismissalPolicy: .immediate) } }
      return
    }
    // The client switched Live Activities off for the app in Settings: nothing to show (no error).
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      _ = try Activity.request(attributes: WorkoutAttributes(), content: content, pushType: nil)
    } catch {
      // e.g. the app is in the background (iOS starts an activity only from the front): the next change retries
      NSLog("Live Activity: \(error)")
    }
  }

  @available(iOS 16.2, *)
  private func end() {
    for act in Activity<WorkoutAttributes>.activities {
      Task { await act.end(nil, dismissalPolicy: .immediate) }
    }
  }
}
