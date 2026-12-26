// Widget extension (WorkoutLive) ONLY. iPhone home-screen widgets (D-125, tracker AJ 3, board ClientWidgets):
// Today (medium / large), Water (small), Workout (small / medium), Food (medium; small = calories ring only).
// The app writes the data (GET me/widget/: today and tomorrow) into the App Group group.com.trainwithvimal.app
// (lib/core/home_widgets/home_widgets_io.dart). With the app closed the widget fetches the same data itself with the
// widget key (`Authorization: Widget <key>`) about every 30 minutes. Same words and colours as the Android widgets.
import SwiftUI
import WidgetKit

let twvGroup = "group.com.trainwithvimal.app"

// MARK: - Data

struct TwvSnapshot {
  var signedIn = false
  var root: [String: Any] = [:]
  var savedAt: Date?

  /// Today's entry (the data carries today and tomorrow, so the widget turns over at midnight offline).
  func day(_ date: Date) -> [String: Any]? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    let key = f.string(from: date)
    return (root["days"] as? [[String: Any]])?.first { ($0["date"] as? String) == key }
  }

  var accent: Color { Color(hex: root["accent"] as? String ?? "#2563EB") }

  /// "Updated 10:42" when the data is more than an hour old (phone offline).
  func updated(_ now: Date) -> String? {
    guard let s = savedAt, now.timeIntervalSince(s) > 3600 else { return nil }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US")
    f.dateFormat = Calendar.current.isDate(s, inSameDayAs: now) ? "h:mm" : "EEE h:mm"
    return "Updated " + f.string(from: s)
  }

  static func load() -> TwvSnapshot {
    let d = UserDefaults(suiteName: twvGroup)
    var s = TwvSnapshot()
    s.signedIn = d?.string(forKey: "twv_signed") == "1"
    if let j = d?.string(forKey: "twv_json"), let data = j.data(using: .utf8),
       let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
      s.root = obj
    } else {
      s.signedIn = false
    }
    if let ms = Double(d?.string(forKey: "twv_saved_at") ?? "") { s.savedAt = Date(timeIntervalSince1970: ms / 1000) }
    return s
  }

  /// Fetch fresh data with the widget key (app closed). A refused key → signed out. Offline → keep the old data.
  static func fetch() async {
    let d = UserDefaults(suiteName: twvGroup)
    guard let api = d?.string(forKey: "twv_api"), let key = d?.string(forKey: "twv_key"), !key.isEmpty,
          let url = URL(string: api + "me/widget/") else { return }
    var req = URLRequest(url: url, timeoutInterval: 15)
    req.setValue("Widget \(key)", forHTTPHeaderField: "Authorization")
    req.setValue("ios-widget", forHTTPHeaderField: "X-Client")
    guard let (data, resp) = try? await URLSession.shared.data(for: req), let http = resp as? HTTPURLResponse else { return }
    if http.statusCode == 200, let body = String(data: data, encoding: .utf8) {
      d?.set(body, forKey: "twv_json")
      d?.set(String(Int(Date().timeIntervalSince1970 * 1000)), forKey: "twv_saved_at")
      d?.set("1", forKey: "twv_signed")
    } else if http.statusCode == 401 || http.statusCode == 403 {
      d?.set("0", forKey: "twv_signed")
      d?.removeObject(forKey: "twv_key")
      d?.removeObject(forKey: "twv_json")
    }
  }
}

struct TwvEntry: TimelineEntry {
  let date: Date
  let snap: TwvSnapshot
}

struct TwvProvider: TimelineProvider {
  func placeholder(in context: Context) -> TwvEntry { TwvEntry(date: Date(), snap: TwvSnapshot()) }

  func getSnapshot(in context: Context, completion: @escaping (TwvEntry) -> Void) {
    completion(TwvEntry(date: Date(), snap: TwvSnapshot.load()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<TwvEntry>) -> Void) {
    Task {
      let old = TwvSnapshot.load()
      if old.savedAt.map({ Date().timeIntervalSince($0) > 25 * 60 }) ?? true { await TwvSnapshot.fetch() }
      let now = Date()
      let snap = TwvSnapshot.load()
      // redraw at midnight too (tomorrow's entry is already in the data)
      let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
      let next = min(now.addingTimeInterval(30 * 60), midnight)
      var entries = [TwvEntry(date: now, snap: snap)]
      if midnight < now.addingTimeInterval(30 * 60) { entries.append(TwvEntry(date: midnight, snap: snap)) }
      completion(Timeline(entries: entries, policy: .after(next)))
    }
  }
}

// MARK: - Helpers

/// Opens the app on a page; `homeWidget` marks it as a widget tap for the app (home_widget).
func twvLink(_ route: String) -> URL {
  var c = URLComponents()
  c.scheme = "twvwidget"
  c.host = "open"
  c.queryItems = [URLQueryItem(name: "route", value: route), URLQueryItem(name: "homeWidget", value: "1")]
  return c.url ?? URL(string: "twvwidget://open?homeWidget=1")!
}

func litres(_ ml: Int) -> String {
  let l = Double(ml) / 1000
  if ml % 1000 == 0 { return String(format: "%.0f L", l) }
  if ml % 100 == 0 { return String(format: "%.1f L", l) }
  return String(format: "%.2f L", l)
}

func kcalText(_ n: Int) -> String {
  let f = NumberFormatter()
  f.numberStyle = .decimal
  f.locale = Locale(identifier: "en_US")
  return f.string(from: NSNumber(value: n)) ?? "\(n)"
}

func mealTime(_ hms: String) -> String {
  let p = hms.split(separator: ":").compactMap { Int($0) }
  guard p.count >= 2 else { return hms }
  let h = p[0] % 12 == 0 ? 12 : p[0] % 12
  return String(format: "%d:%02d %@", h, p[1], p[0] >= 12 ? "pm" : "am")
}

/// "Sun, 20 Dec"
func dayLabel(_ d: Date) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US")
  f.dateFormat = "EEE, d MMM"
  return f.string(from: d)
}

func int(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? Int(v as? String ?? "") ?? 0 }
func dbl(_ v: Any?) -> Double { (v as? NSNumber)?.doubleValue ?? 0 }
func obj(_ v: Any?) -> [String: Any]? { v as? [String: Any] }

let twvOk = Color(red: 0.13, green: 0.77, blue: 0.37)
let twvAmber = Color(red: 0.96, green: 0.62, blue: 0.04)
let twvViolet = Color(red: 0.65, green: 0.55, blue: 0.98)

/// Widget ground: white on a light phone, a soft grey on a dark one (Probid 25 Dec: pure black was too dark).
let twvBg = Color(UIColor { $0.userInterfaceStyle == .dark
  ? UIColor(red: 0x2C / 255, green: 0x2E / 255, blue: 0x35 / 255, alpha: 1) : .systemBackground })

extension View {
  /// iOS 17 wants the widget's ground as a container background.
  @ViewBuilder func twvGround() -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { twvBg }
    } else {
      padding().background(twvBg)
    }
  }
}

struct Ring: View {
  var parts: [(Double, Color)]
  var line: CGFloat = 7
  var body: some View {
    ZStack {
      Circle().stroke(Color(.systemGray5), lineWidth: line)
      ForEach(0..<parts.count, id: \.self) { i in
        let start = parts.prefix(i).reduce(0.0) { $0 + max(0, $1.0) }
        Circle()
          .trim(from: CGFloat(min(1, start)), to: CGFloat(min(1, start + max(0, parts[i].0))))
          .stroke(parts[i].1, style: StrokeStyle(lineWidth: line, lineCap: .round))
          .rotationEffect(.degrees(-90))
      }
    }
  }
}

struct Bar: View {
  var frac: Double
  var color: Color
  var height: CGFloat = 4
  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(Color(.systemGray5))
        Capsule().fill(color).frame(width: max(height, g.size.width * min(1, max(0, frac))))
          .opacity(frac > 0 ? 1 : 0)
      }
    }
    .frame(height: height)
  }
}

struct Header: View {
  var icon: String
  var title: String
  var right: String = ""
  var accent: Color
  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.primary.opacity(0.8))
      Text(title).font(.system(size: 11, weight: .bold)).foregroundStyle(Color.primary.opacity(0.8)).lineLimit(1)
      Spacer(minLength: 4)
      if !right.isEmpty { Text(right).font(.system(size: 11, weight: .heavy)).foregroundStyle(accent).lineLimit(1) }
    }
  }
}

struct SignedOutView: View {
  var accent: Color
  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: "figure.strengthtraining.traditional").font(.title2).foregroundStyle(accent)
      Text("Sign in to see your day").font(.system(size: 13, weight: .bold)).multilineTextAlignment(.center)
      Text("Open app").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(accent))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .widgetURL(twvLink("/home"))
  }
}

/// "Your plan starts from Mon, 21 Dec" / "No current plan" (Home's words) and out-of-date data.
func noPlan(_ starts: [String: Any]?) -> (String, String) {
  guard let s = starts, let ds = s["start_date"] as? String else { return ("No current plan", "Your coach will add your plan soon.") }
  let i = DateFormatter(); i.locale = Locale(identifier: "en_US_POSIX"); i.dateFormat = "yyyy-MM-dd"
  let o = DateFormatter(); o.locale = Locale(identifier: "en_US"); o.dateFormat = "EEE, d MMM"
  let label = i.date(from: ds).map { o.string(from: $0) } ?? ds
  return ("Your plan starts from \(label)", "Your workouts and meals show here from then.")
}

struct EmptyView2: View {
  var title: String
  var sub: String
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title).font(.system(size: 14, weight: .heavy)).lineLimit(2)
      Text(sub).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(2)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

// MARK: - Today (medium / large)

struct TodayView: View {
  let e: TwvEntry
  var body: some View {
    let s = e.snap
    Group {
      if !s.signedIn { SignedOutView(accent: s.accent) } else { content(s) }
    }
    .twvGround()
  }

  @ViewBuilder func content(_ s: TwvSnapshot) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Header(icon: "sun.max", title: "Today", right: dayLabel(e.date), accent: s.accent)
      if let day = s.day(e.date) {
        let wk = obj(day["workout"]) ?? [:]
        let food = obj(day["food"]) ?? [:]
        if (wk["no_plan"] as? Bool ?? false) && !(food["has_plan"] as? Bool ?? false) {
          let (t, sub) = noPlan(obj(day["package_starts"]))
          EmptyView2(title: t, sub: sub)
        } else {
          rows(s, day, wk, food)
        }
      } else {
        EmptyView2(title: "Open the app to update", sub: "Your day shows here once the phone is online.")
      }
      if let u = s.updated(e.date) { Text(u).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
    }
    .widgetURL(twvLink("/home"))
  }

  @ViewBuilder func rows(_ s: TwvSnapshot, _ day: [String: Any], _ wk: [String: Any], _ food: [String: Any]) -> some View {
    let n = int(wk["exercises"])
    let ex = n == 1 ? "1 exercise" : "\(n) exercises"
    let (wName, wSub, wEm, wCol): (String, String, String, Color) = {
      if wk["no_plan"] as? Bool ?? false { return ("Workout", "No workout plan", "", .secondary) }
      if wk["is_rest"] as? Bool ?? false { return ("Rest day", "Rest and recover", "", .secondary) }
      if wk["done"] as? Bool ?? false { return (wk["name"] as? String ?? "", ex, "Done ✓", twvOk) }
      if wk["in_progress"] as? Bool ?? false { return (wk["name"] as? String ?? "", ex, "In progress", s.accent) }
      return ((wk["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Workout", ex, "Not started", .secondary)
    }()
    VStack(alignment: .leading, spacing: 5) {
      Link(destination: twvLink("/train")) { row("dumbbell", s.accent, wName, wSub, wEm, wCol) }
      if let nm = obj(food["next_meal"]) {
        let pre = (nm["pill"] as? String) == "to_log" ? "To log · " : "Up next · "
        Link(destination: twvLink("/food?meal=\(int(nm["id"]))")) {
          row("fork.knife", twvOk, nm["name"] as? String ?? "", pre + mealTime(nm["time"] as? String ?? ""), kcalText(int(nm["kcal"])) + " kcal", .primary)
        }
      } else {
        Link(destination: twvLink("/food")) {
          row("fork.knife", twvOk, "Food", (food["all_logged"] as? Bool ?? false) ? "All meals logged for today"
              : ((food["has_plan"] as? Bool ?? false) ? "No meals today" : "No meal plan"), "", .primary)
        }
      }
      let w = obj(food["water"]) ?? [:]
      Link(destination: twvLink((w["assigned"] as? Bool ?? false) ? "/food?water=1" : "/food")) {
        if w["assigned"] as? Bool ?? false {
          let ml = int(w["ml"]), goal = max(1, int(w["goal_ml"]))
          HStack(spacing: 8) {
            icon("drop", .blue)
            Text("Water").font(.system(size: 12, weight: .bold))
            Text("\(litres(ml)) of \(litres(goal))").font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 4)
            Bar(frac: Double(ml) / Double(goal), color: ml >= goal ? twvOk : s.accent, height: 5).frame(width: 54)
          }
        } else {
          row("drop", .blue, "Water", "Water not assigned", "", .secondary)
        }
      }
      if let ci = obj(day["checkin"]) {
        let q = ci["questions"].map { int($0) }.map { $0 == 1 ? "1 question" : "\($0) questions" } ?? ""
        let st = ci["status"] as? String ?? ""
        Link(destination: twvLink("/checkins")) {
          row("list.clipboard", .orange, ci["title"] as? String ?? "", q, st == "sent" ? "Sent ✓" : (st == "late" ? "Late" : "Due today"),
              st == "sent" ? twvOk : .orange)
        }
      }
    }
  }

  func icon(_ name: String, _ c: Color) -> some View {
    Image(systemName: name).font(.system(size: 11, weight: .semibold)).foregroundStyle(c)
      .frame(width: 22, height: 22).background(RoundedRectangle(cornerRadius: 7).fill(c.opacity(0.14)))
  }

  func row(_ ic: String, _ c: Color, _ name: String, _ sub: String, _ em: String, _ emColor: Color) -> some View {
    HStack(spacing: 8) {
      icon(ic, c)
      Text(name).font(.system(size: 12, weight: .bold)).lineLimit(1)
      Text(sub).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
      Spacer(minLength: 4)
      if !em.isEmpty { Text(em).font(.system(size: 11, weight: .bold)).foregroundStyle(emColor).lineLimit(1) }
    }
  }
}

struct TodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TwvToday", provider: TwvProvider()) { TodayView(e: $0) }
      .configurationDisplayName("Today")
      .description("Workout, next meal, water and check-in")
      .supportedFamilies([.systemMedium, .systemLarge])
  }
}

// MARK: - Water (small)

struct WaterView: View {
  let e: TwvEntry
  var body: some View {
    let s = e.snap
    Group {
      if !s.signedIn { SignedOutView(accent: s.accent) } else {
        let w = obj(obj(s.day(e.date)?["food"])?["water"])
        VStack(spacing: 8) {
          Header(icon: "drop", title: "Water", accent: s.accent)
          if let w = w, w["assigned"] as? Bool ?? false {
            let ml = int(w["ml"]), goal = max(1, int(w["goal_ml"]))
            let done = ml >= goal
            ZStack {
              Ring(parts: [(Double(ml) / Double(goal), done ? twvOk : s.accent)])
              VStack(spacing: 0) {
                Text(litres(ml)).font(.system(size: 15, weight: .heavy))
                Text("of \(litres(goal))").font(.system(size: 10)).foregroundStyle(.secondary)
              }
            }
            .frame(width: 66, height: 66)
            Text(done ? "Goal reached" : "Log water").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
              .padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(done ? twvOk : s.accent))
          } else {
            Spacer()
            Text(w == nil ? "Open the app to update" : "Water not assigned").font(.system(size: 12)).foregroundStyle(.secondary)
              .multilineTextAlignment(.center)
            Spacer()
          }
        }
        // iPhone widgets cannot show a popup: the tap opens the app on the Log water sheet
        .widgetURL(twvLink("/food?water=1"))
      }
    }
    .twvGround()
  }
}

struct WaterWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TwvWater", provider: TwvProvider()) { WaterView(e: $0) }
      .configurationDisplayName("Water")
      .description("Water today and Log water")
      .supportedFamilies([.systemSmall])
  }
}

// MARK: - Workout (small; medium = with the exercise list, Probid 25 Dec)

struct WorkoutView: View {
  @Environment(\.widgetFamily) var family
  let e: TwvEntry
  var body: some View {
    let s = e.snap
    Group {
      if !s.signedIn { SignedOutView(accent: s.accent) } else { content(s) }
    }
    .twvGround()
  }

  func kindLine(_ wk: [String: Any]) -> String {
    let m = int(wk["minutes"])
    return ((wk["kind"] as? String) == "cardio" ? "Cardio" : "Strength") + (m > 0 ? " · ~\(m) min" : "")
  }

  /// "6 exercises · 22 sets", or "9 of 22 sets done" while in progress.
  func setsLine(_ wk: [String: Any]) -> String {
    let n = int(wk["exercises"]), sets = int(wk["sets"])
    if (wk["in_progress"] as? Bool ?? false) && sets > 0 { return "\(int(wk["sets_done"])) of \(sets) sets done" }
    return (n == 1 ? "1 exercise" : "\(n) exercises") + (sets > 0 ? " · \(sets) sets" : "")
  }

  /// "Last time: Thu · 48 min".
  func lastLine(_ wk: [String: Any]) -> String? {
    guard let l = obj(wk["last"]), let ds = l["date"] as? String else { return nil }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: ds) else { return nil }
    f.locale = Locale(identifier: "en_US")
    f.dateFormat = "EEE"
    let m = int(l["minutes"])
    return "Last time: " + f.string(from: d) + (m > 0 ? " · \(m) min" : "")
  }

  @ViewBuilder func content(_ s: TwvSnapshot) -> some View {
    let day = s.day(e.date)
    let wk = obj(day?["workout"])
    let rest = wk?["is_rest"] as? Bool ?? false
    let big = family == .systemMedium
    let going = wk?["in_progress"] as? Bool ?? false
    let done = wk?["done"] as? Bool ?? false
    let plain = wk == nil || rest || (wk?["no_plan"] as? Bool ?? false)
    let badge = plain || !big ? "" : (done ? "Done ✓" : going ? "In progress" : "Not started")
    VStack(alignment: .leading, spacing: 2) {
      Header(icon: rest ? "moon" : "dumbbell", title: rest ? "Rest day" : "Today’s workout",
             right: s.updated(e.date) == nil ? badge : "", accent: done ? twvOk : s.accent).padding(.bottom, 4)
      HStack(alignment: .top, spacing: 12) {
        left(s, day, wk, rest, big)
        if big, let ex = listFor(wk, plain: plain, rest: rest), !ex.isEmpty {
          Rectangle().fill(Color(.systemGray4)).frame(width: 1)
          ExerciseList(ex: ex, done: done, accent: s.accent).frame(maxWidth: .infinity)
        }
      }
      if let u = s.updated(e.date) { Text(u).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary) }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .widgetURL(twvLink(big ? "/train" : startRoute(wk)))
  }

  /// Big widget list: today's exercises, or on a rest day the next workout's (Probid 26 Dec).
  func listFor(_ wk: [String: Any]?, plain: Bool, rest: Bool) -> [[String: Any]]? {
    guard let wk = wk else { return nil }
    if rest { return obj(wk["next"])?["ex_list"] as? [[String: Any]] }
    return plain ? nil : wk["ex_list"] as? [[String: Any]]
  }

  func weekday(_ iso: String) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: iso) else { return "" }
    f.dateFormat = "EEE"
    return f.string(from: d)
  }

  @ViewBuilder func left(_ s: TwvSnapshot, _ day: [String: Any]?, _ wk: [String: Any]?, _ rest: Bool, _ big: Bool) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      if let wk = wk {
        if wk["no_plan"] as? Bool ?? false {
          let (t, _) = noPlan(obj(day?["package_starts"]))
          Text(t).font(.system(size: 15, weight: .heavy)).lineLimit(3)
        } else if rest {
          Text("Rest and recover").font(.system(size: 17, weight: .heavy)).lineLimit(2)
          Text((wk["rest_note"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "A short walk and some stretching is enough.")
            .font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(big ? 2 : 3)
          if big, let nx = obj(wk["next"]) {
            Text("Next: \(nx["name"] as? String ?? "Workout") · \(weekday(nx["date"] as? String ?? ""))")
              .font(.system(size: 11.5, weight: .bold)).foregroundStyle(Color.primary.opacity(0.85)).lineLimit(1).padding(.top, 2)
          }
        } else if wk["done"] as? Bool ?? false {
          Text(wk["name"] as? String ?? "").font(.system(size: 17, weight: .heavy)).lineLimit(2)
          Text((wk["done_line"] as? String ?? "").replacingOccurrences(of: "Done · ", with: ""))
            .font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(2)
          Spacer(minLength: 0)
          Label("Done", systemImage: "checkmark.circle").font(.system(size: 12, weight: .bold)).foregroundStyle(twvOk)
        } else {
          let going = wk["in_progress"] as? Bool ?? false
          let sets = int(wk["sets"])
          Text((wk["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Workout").font(.system(size: 17, weight: .heavy)).lineLimit(big ? 1 : 2)
          Text(kindLine(wk)).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
          Text(setsLine(wk)).font(.system(size: 11.5, weight: big ? .bold : .regular))
            .foregroundStyle(big ? Color.primary.opacity(0.85) : Color.secondary).lineLimit(1)
          if big, let l = lastLine(wk) { Text(l).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1) }
          if big && going && sets > 0 { Bar(frac: Double(int(wk["sets_done"])) / Double(sets), color: s.accent).padding(.top, 4) }
          Spacer(minLength: 0)
          let btn = Label(going ? (big ? "Continue" : "Continue workout") : "Start workout", systemImage: "play.fill")
            .font(.system(size: 12, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 7)
            .background(Capsule().fill(s.accent))
          if big { Link(destination: twvLink(startRoute(wk))) { btn } } else { btn }
        }
      } else {
        Text("Open the app").font(.system(size: 15, weight: .heavy))
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  /// Small widgets have one tap: Start workout (logger) when there is one to start, else Train.
  func startRoute(_ wk: [String: Any]?) -> String {
    guard let wk = wk, !(wk["no_plan"] as? Bool ?? false), !(wk["is_rest"] as? Bool ?? false), !(wk["done"] as? Bool ?? false)
    else { return "/train" }
    if wk["in_progress"] as? Bool ?? false { return "/train/workout" }
    return "/train/workout?start=\(wk["day_id"].map { "\(int($0))" } ?? "")"
  }
}

/// Up to 6 exercises filling the widget to the bottom; more = "+N more" on the last row. A done exercise: green
/// tick and "4/4 sets"; part done: part ring and "1/3 sets" in the brand colour; not started: sets × reps.
struct ExerciseList: View {
  let ex: [[String: Any]]
  let done: Bool
  let accent: Color
  var body: some View {
    let rows = ex.count > 6 ? 5 : ex.count
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<rows, id: \.self) { i in
        let e = ex[i]
        let sets = int(e["sets"])
        let got = done ? sets : int(e["sets_done"])
        let full = sets > 0 && got >= sets
        let part = got > 0 && got < sets
        let col: Color = full ? twvOk : part ? accent : .secondary
        HStack(spacing: 7) {
          ZStack {
            if full {
              Circle().fill(twvOk)
              Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(.white)
            } else {
              Circle().stroke(part ? accent : Color(.systemGray4), lineWidth: 1.5)
              if part { PieSlice(frac: Double(got) / Double(sets)).fill(accent).padding(3) }
            }
          }
          .frame(width: 16, height: 16)
          Text(e["name"] as? String ?? "").font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(full ? twvOk : part ? accent : Color.primary.opacity(0.85)).lineLimit(1)
          Spacer(minLength: 4)
          Text(got > 0 && !done ? "\(got)/\(sets) sets" : (e["line"] as? String ?? ""))
            .font(.system(size: 11, weight: part ? .bold : .regular)).foregroundStyle(col).lineLimit(1)
        }
        .frame(maxHeight: .infinity)
      }
      if ex.count > 6 {
        Text("+\(ex.count - 5) more").font(.system(size: 11)).foregroundStyle(.secondary).padding(.leading, 23)
          .frame(maxHeight: .infinity)
      }
    }
  }
}

struct PieSlice: Shape {
  var frac: Double
  func path(in r: CGRect) -> Path {
    var p = Path()
    let c = CGPoint(x: r.midX, y: r.midY)
    p.move(to: c)
    p.addArc(center: c, radius: min(r.width, r.height) / 2, startAngle: .degrees(-90),
             endAngle: .degrees(-90 + 360 * min(1, max(0, frac))), clockwise: false)
    p.closeSubpath()
    return p
  }
}

struct WorkoutWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TwvWorkout", provider: TwvProvider()) { WorkoutView(e: $0) }
      .configurationDisplayName("Workout")
      .description("Today's workout: exercises, sets done and Start workout")
      .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// MARK: - Food (medium; small = ring only)

struct FoodView: View {
  @Environment(\.widgetFamily) var family
  let e: TwvEntry
  var body: some View {
    let s = e.snap
    Group {
      if !s.signedIn { SignedOutView(accent: s.accent) } else { content(s) }
    }
    .twvGround()
  }

  @ViewBuilder func content(_ s: TwvSnapshot) -> some View {
    let day = s.day(e.date)
    let f = obj(day?["food"])
    if let f = f, f["has_plan"] as? Bool ?? false {
      let target = int(f["kcal_target"]), eaten = int(f["kcal_eaten"])
      let off = min(int(f["kcal_off_plan"]), eaten)
      let t = Double(max(1, target))
      let ring = ZStack {
        Ring(parts: [(Double(eaten - off) / t, s.accent), (Double(off) / t, twvAmber)], line: 6)
        VStack(spacing: 0) {
          Text(kcalText(int(f["kcal_left"]))).font(.system(size: 15, weight: .heavy))
          Text("kcal left").font(.system(size: 9.5)).foregroundStyle(.secondary)
        }
      }
      if family == .systemSmall {
        VStack(spacing: 8) {
          Header(icon: "fork.knife", title: "Food", accent: s.accent)
          ring.frame(width: 80, height: 80)
        }
        .widgetURL(twvLink("/food"))
      } else {
        VStack(alignment: .leading, spacing: 6) {
          Header(icon: "fork.knife", title: "Food", right: target > 0 ? "\(kcalText(target)) kcal plan" : "", accent: s.accent)
          HStack(spacing: 14) {
            ring.frame(width: 58, height: 58)
            VStack(spacing: 4) {
              macro("Protein", obj(f["protein"]), s.accent)
              macro("Carbs", obj(f["carbs"]), twvAmber)
              macro("Fat", obj(f["fat"]), twvViolet)
            }
          }
          Divider()
          if let nm = obj(f["next_meal"]) {
            let id = int(nm["id"])
            HStack(spacing: 8) {
              Link(destination: twvLink("/food?meal=\(id)")) {
                VStack(alignment: .leading, spacing: 1) {
                  Text("\((nm["pill"] as? String) == "to_log" ? "To log" : "Up next") · \(nm["name"] as? String ?? "") · \(mealTime(nm["time"] as? String ?? ""))")
                    .font(.system(size: 12, weight: .bold)).lineLimit(1)
                  Text([nm["foods"] as? String ?? "", "\(kcalText(int(nm["kcal"]))) kcal"].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
              }
              Spacer(minLength: 4)
              Link(destination: twvLink("/food?meal=\(id)&eat=1")) {
                Label("Mark as eaten", systemImage: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(s.accent)
                  .padding(.horizontal, 10).padding(.vertical, 5).overlay(Capsule().stroke(s.accent, lineWidth: 1.5))
              }
            }
          } else {
            Label((f["all_logged"] as? Bool ?? false) ? "All meals logged for today" : "No meals today", systemImage: "checkmark.circle")
              .font(.system(size: 12, weight: .bold)).foregroundStyle((f["all_logged"] as? Bool ?? false) ? twvOk : .secondary)
          }
          if let u = s.updated(e.date) { Text(u).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
        }
        .widgetURL(twvLink("/food"))
      }
    } else {
      VStack(alignment: .leading, spacing: 6) {
        Header(icon: "fork.knife", title: "Food", accent: s.accent)
        let (t, sub) = f == nil ? ("Open the app to update", "Your day shows here once the phone is online.") : noPlan(obj(day?["package_starts"]))
        EmptyView2(title: t, sub: sub)
      }
      .widgetURL(twvLink(day?["package_starts"] is [String: Any] ? "/package" : "/food"))
    }
  }

  func macro(_ name: String, _ m: [String: Any]?, _ c: Color) -> some View {
    let target = dbl(m?["target"]), eaten = dbl(m?["eaten"])
    let left = (m?["left"] is NSNull || m?["left"] == nil) ? nil : int(m?["left"])
    return VStack(spacing: 2) {
      HStack {
        Text(name).font(.system(size: 11)).foregroundStyle(.secondary)
        Spacer()
        Text(left.map { "\($0) g left" } ?? "–").font(.system(size: 11, weight: .bold))
      }
      Bar(frac: target > 0 ? eaten / target : 0, color: c)
    }
  }
}

struct FoodWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TwvFood", provider: TwvProvider()) { FoodView(e: $0) }
      .configurationDisplayName("Food")
      .description("Calories, protein, carbs, fat and your next meal")
      .supportedFamilies([.systemSmall, .systemMedium])
  }
}
