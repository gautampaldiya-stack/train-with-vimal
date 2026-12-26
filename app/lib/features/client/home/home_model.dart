import 'package:twv/core/safe_notifier.dart';
import 'dart:async';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../../app/units.dart';
import '../../../core/live/fresh.dart';

/// Data of the client Home (`GET me/home/`) and every write it makes. Writes change the
/// numbers on screen at once and go through the outbox, so they also work offline.
class HomeController extends SafeNotifier {
  HomeController() {
    _sub = Services.realtime.events.where((e) => _reloadOn.contains(e.event)).listen((_) => load());
    // Anything saved anywhere (a check-in, workout, meal, water, weight from another page or device), the app back
    // in front: refresh the cards (Probid 7 Dec 2026). Home's own quick writes reload themselves.
    _synced = Fresh.on(load);
  }

  static const _cacheKey = 'me/home';
  static const _reloadOn = {'notification', 'checkin_reviewed', 'session_booked', 'plan_updated'};
  StreamSubscription? _sub, _synced;

  HomeData? data;
  ApiError? error;
  bool _busy = false;

  @override
  void dispose() {
    _sub?.cancel();
    _synced?.cancel();
    super.dispose();
  }

  /// Edit home's card order lives on this phone only, per signed-in client (Probid 17 Nov: not in the database).
  static String get _layoutKey => 'twv.home.layout.${Services.session.me?.id ?? ''}';
  List<String>? _local;

  HomeData _withLayout(Map<String, dynamic> j) {
    final l = _local;
    if (l != null) j['layout'] = [...l];
    return HomeData(j);
  }

  Future<void> start() async {
    try {
      _local = (await SharedPreferences.getInstance()).getStringList(_layoutKey);
    } catch (_) {}
    final c = await Services.cache.read(_cacheKey);
    // The saved Home is shown at once only when it is today's. A Home saved on another day (app opened the next
    // morning, slow or failed first load) showed yesterday as "today" (phone test 23 Dec): load fresh instead.
    if (c is Map && data == null && _isToday(c['date'])) {
      data = _withLayout(Map<String, dynamic>.from(c));
      notifyListeners();
    }
    await load();
  }

  static bool _isToday(Object? d) {
    final t = DateTime.tryParse('$d');
    final n = DateTime.now();
    return t != null && t.year == n.year && t.month == n.month && t.day == n.day;
  }

  bool _again = false;

  Future<void> load() async {
    if (isDisposed) return;
    if (_busy) {
      _again = true; // asked again while loading: load once more after this one, never keep the older answer
      return;
    }
    _busy = true;
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/home/');
      unawaited(Services.cache.write(_cacheKey, j));
      data = _withLayout(Map<String, dynamic>.from(j));
      error = null;
    } on ApiError catch (e) {
      error = e;
    } finally {
      _busy = false;
      notifyListeners();
      if (_again) {
        _again = false;
        unawaited(load());
      }
    }
  }

  void changed() => notifyListeners();

  String get _day => DateFormat('yyyy-MM-dd').format(data!.date);

  Future<void> _send(String path, Map<String, dynamic> body, {bool reload = false}) async {
    try {
      await Services.outbox.enqueue('POST', path, {...body, 'date': _day}, tag: 'home:$path');
      if (reload) unawaited(load());
    } on ApiError catch (_) {
      unawaited(load()); // the server said no: show its numbers again
    }
  }

  // Water: 250 ml a glass. The water habit follows it on the server too.
  void addWater(int ml) {
    final d = data!;
    d.waterMl = (d.waterMl + ml).clamp(0, 10000);
    for (final h in d.habits.where((h) => h.isWater)) {
      h.value = h.unit == 'ml' ? d.waterMl : d.waterMl ~/ 250;
      h.done = h.target > 0 && h.value >= h.target;
    }
    changed();
    _send('me/food-log/water/', {'ml': ml});
  }

  /// Water sheet: the day's total (ml), like the Food page water card.
  void setWater(int total) {
    final d = data!;
    d.waterMl = total.clamp(0, 10000);
    for (final h in d.habits.where((h) => h.isWater)) {
      h.value = h.unit == 'ml' ? d.waterMl : d.waterMl ~/ 250;
      h.done = h.target > 0 && h.value >= h.target;
    }
    changed();
    _send('me/food-log/water/', {'total': d.waterMl});
  }

  void setMeal(HomeMeal m, bool eaten) {
    final d = data!;
    final sign = eaten ? 1 : -1;
    m.pill = eaten ? 'logged' : 'to_log';
    d.eaten = [for (final (i, v) in d.eaten.indexed) v + sign * [m.kcal, m.protein, m.carbs, m.fat][i]];
    changed();
    _send('me/food/meals/${m.id}/${eaten ? 'eat' : 'unlog'}/', {}, reload: true);
  }

  void setHabit(HomeHabit h, {int? value, bool? done}) {
    if (value != null) {
      h.value = value;
      h.done = h.target > 0 && value >= h.target;
    }
    if (done != null) h.done = done;
    changed();
    _send('me/habits/${h.id}/log/', h.counter ? {'value': h.value} : {'done': h.done});
  }

  void setSupplement(HomeSupplement s, bool taken) {
    s.taken = taken;
    changed();
    _send('me/supplements/${s.id}/', {'taken': taken});
  }

  /// Edit home → Done: the new card order shows at once and is kept on this phone only (Probid 17 Nov).
  void saveLayout(List<String> layout) {
    _local = [...layout];
    data!.json['layout'] = layout;
    changed();
    unawaited(SharedPreferences.getInstance().then((p) => p.setStringList(_layoutKey, layout)).then((_) {}, onError: (_) {}));
  }

  /// Tapping a notification reads it (Probid 17 Nov).
  void readOne(HomeNotice n) {
    if (n.read) return;
    n.read = true;
    final d = data!;
    d.unread = d.unread > 0 ? d.unread - 1 : 0;
    changed();
    if (n.id.isNotEmpty) _send('notifications/${n.id}/read/', {});
  }

  void readAll() {
    for (final n in data!.notices) {
      n.read = true;
    }
    data!.unread = 0;
    changed();
    _send('notifications/read_all/', {});
  }
}

DateTime _date(dynamic v) => DateTime.parse('$v');
DateTime? _dateOr(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

class HomeData {
  HomeData(this.json)
      : date = _date(json['date']),
        week = json['week'] as int?,
        weeks = json['weeks'] as int?,
        firstName = '${json['first_name'] ?? ''}',
        initials = '${json['initials'] ?? ''}',
        goal = '${json['goal'] ?? ''}',
        strip = [for (final d in (json['strip'] as List? ?? const [])) HomeDay(d as Map<String, dynamic>)],
        waterMl = _n((json['water'] as Map?)?['ml']).toInt(),
        waterGoal = _n((json['water'] as Map?)?['goal_ml'] ?? 3000).toInt(),
        meals = [for (final m in (json['meals'] as List? ?? const [])) HomeMeal(m as Map<String, dynamic>)],
        target = _macros(json['macros_target']),
        eaten = _macros(json['eaten']),
        habits = [for (final h in (json['habits'] as List? ?? const [])) HomeHabit(h as Map<String, dynamic>)],
        soon = [
          for (final h in (json['habits_soon'] as List? ?? const [])) (name: '${h['name']}', starts: _date(h['starts'])),
        ],
        packageStarts = json['package_starts'] == null
            ? null
            : (name: '${json['package_starts']['name']}', starts: _date(json['package_starts']['start_date'])),
        supplements = [for (final s in (json['supplements'] as List? ?? const [])) HomeSupplement(s as Map<String, dynamic>)]
          ..sort((a, b) => a.order.compareTo(b.order)),
        coming = [for (final c in (json['coming_up'] as List? ?? const [])) (c as Map).cast<String, dynamic>()],
        notices = [for (final n in (json['notices'] as List? ?? const [])) HomeNotice(n as Map<String, dynamic>)],
        unread = _n(json['unread']).toInt(),
        session = json['session'] == null ? null : HomeSession(json['session'] as Map<String, dynamic>),
        coach = (json['trainer'] as Map?)?.cast<String, dynamic>(),
        note = (json['trainer_note'] as Map?)?.cast<String, dynamic>();

  final Map<String, dynamic> json;
  final DateTime date;
  final int? week, weeks;
  final String firstName, initials, goal;
  final List<HomeDay> strip;
  int waterMl;
  final int waterGoal;
  final List<HomeMeal> meals;
  final List<num>? target;
  List<num> eaten;
  final List<HomeHabit> habits;
  final List<({String name, DateTime starts})> soon;

  /// No package runs yet but one waits: "Your plan starts on …" on the workout card (D-97).
  final ({String name, DateTime starts})? packageStarts;
  final List<HomeSupplement> supplements;
  final List<Map<String, dynamic>> coming;
  final List<HomeNotice> notices;
  int unread;
  final HomeSession? session;
  final Map<String, dynamic>? coach, note;

  static List<num> _macros(dynamic m) => m is Map ? [for (final k in ['kcal', 'protein', 'carbs', 'fat']) _n(m[k])] : [0, 0, 0, 0];

  String get coachFirst => '${coach?['full_name'] ?? 'Your coach'}'.split(' ').first;
  int get todayIndex => strip.indexWhere((d) => d.today);
}

class HomeDay {
  HomeDay(Map<String, dynamic> j)
      : date = _date(j['date']),
        today = j['today'] == true,
        rest = j['is_rest'] == true,
        restWork = j['rest_work'] == true,
        noPlan = j['no_plan'] == true,
        name = '${j['name'] ?? ''}',
        cardio = j['kind'] == 'cardio',
        minutes = _n(j['minutes']).toInt(),
        exercises = [for (final e in (j['exercises'] as List? ?? const [])) (name: '${e['name']}', line: '${e['line']}')],
        done = j['done'] == true,
        inProgress = j['in_progress'] == true,
        exercisesDone = _n(j['exercises_done']).toInt(),
        doneLine = '${j['done_line'] ?? ''}';
  final DateTime date;
  final bool today, rest, cardio, done, inProgress;

  /// A rest day with the coach's exercises (cardio, mobility): a normal workout, labelled as a rest day (Probid 1 Dec).
  final bool restWork;

  /// No workout plan covers this day (Probid 2026-11-04: "Plan not assigned yet", not "Rest and recover").
  final bool noPlan;
  final String name, doneLine;
  final int minutes, exercisesDone;
  final List<({String name, String line})> exercises;
}

class HomeMeal {
  HomeMeal(Map<String, dynamic> j)
      : id = _n(j['id']).toInt(),
        name = '${j['name']}',
        time = '${j['time'] ?? ''}',
        pill = '${j['pill'] ?? ''}',
        foods = '${j['foods'] ?? ''}',
        kcal = _n(j['kcal']),
        protein = _n(j['protein']),
        carbs = _n(j['carbs']),
        fat = _n(j['fat']);
  final int id;
  final String name, time, foods;
  String pill;

  final num kcal, protein, carbs, fat;
  bool get eaten => pill == 'logged';
  bool get open => pill != 'logged' && pill != 'skipped';
}

/// Home Food card "Up next" (Probid 2026-11-04): the first of today's meals that is not logged or skipped.
/// It moves on only when that meal is logged or skipped (no clock tick); all done: null.
HomeMeal? upNextMeal(List<HomeMeal> meals) => meals.where((m) => m.open).firstOrNull;

class HomeHabit {
  HomeHabit(Map<String, dynamic> j)
      : id = '${j['id']}',
        name = '${j['name']}',
        counter = j['kind'] == 'counter',
        target = _n(j['target']).toInt(),
        unit = '${j['unit'] ?? ''}',
        icon = '${j['icon'] ?? 'habit'}',
        value = _n(j['value']).toInt(),
        done = j['done'] == true;
  final String id, name, unit, icon;
  final bool counter;
  final int target;
  int value;
  bool done;
  bool get isWater => icon == 'water' && counter;
  bool get isSleep => icon == 'sleep' && counter;
  double get ratio => counter ? (target > 0 ? value / target : 0) : (done ? 1 : 0);
}

class HomeSupplement {
  HomeSupplement(Map<String, dynamic> j)
      : id = _n(j['id']).toInt(),
        name = '${j['name']}',
        dose = '${j['dose'] ?? ''}',
        timing = '${j['timing'] ?? ''}',
        due = j['due'] != false,
        taken = j['taken'] == true;
  final int id;
  final String name, dose, timing;
  final bool due;
  bool taken;

  static const _order = ['breakfast', 'morning', 'pre_workout', 'post_workout', 'any', 'night', 'before_bed'];
  int get order => _order.indexOf(timing);

  /// "1 tablet · night, before bed", like the board.
  String get line {
    final when = switch (timing) {
      'breakfast' => 'with breakfast',
      'morning' => 'morning',
      'pre_workout' => 'before training',
      'post_workout' => 'after training',
      'night' => 'night',
      'before_bed' => 'night, before bed',
      _ => 'any time',
    };
    return dose.isEmpty ? when : '${dose.split(' · ').first} · $when';
  }
}

class HomeNotice {
  HomeNotice(Map<String, dynamic> j)
      : id = '${j['id'] ?? ''}',
        title = '${j['title']}',
        body = '${j['body'] ?? ''}',
        at = _dateOr(j['created_at']) ?? DateTime.now(),
        read = j['read'] == true,
        event = '${j['event'] ?? ''}',
        route = '${(j['data'] as Map?)?['route'] ?? ''}',
        image = '${j['image_url'] ?? ''}';
  final String id, title, body, event, route, image;
  final DateTime at;
  bool read;
}

class HomeSession {
  HomeSession(Map<String, dynamic> j)
      : start = _dateOr(j['start'])!,
        end = _dateOr(j['end'])!,
        place = '${j['place'] ?? ''}',
        isCall = j['is_call'] == true,
        coach = '${(j['trainer'] as Map?)?['full_name'] ?? ''}'.split(' ').first;
  final DateTime start, end;
  final String place, coach;
  final bool isCall;
  int get minutes => end.difference(start).inMinutes;
}

// ─────────────────────────────── Text helpers (board wording)

final _inNum = NumberFormat.decimalPattern('en_IN');
String inNum(num v) => _inNum.format(v.round());

/// 1500 → "1.5 L", 3000 → "3 L", 1750 → "1.75 L"; "51 fl oz" for a client in ounces (D-105).
String litres(int ml) {
  if (U.oz) return '${(ml / U.mlPerOz).round()} fl oz';
  final dec = ml % 1000 == 0 ? 0 : (ml % 500 == 0 ? 1 : 2);
  var s = (ml / 1000).toStringAsFixed(dec);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return '$s L';
}

String glasses(int n) => '$n ${n == 1 ? 'glass' : 'glasses'}';
String dayShort(DateTime d) => DateFormat('EEE, d MMM').format(d);
String clock(DateTime t) => DateFormat('h:mm a').format(t).toLowerCase();

/// "08:00:00" → "8:00 am".
String mealTime(String hms) {
  final p = hms.split(':');
  if (p.length < 2) return hms;
  return clock(DateTime(2000, 1, 1, int.tryParse(p[0]) ?? 0, int.tryParse(p[1]) ?? 0));
}

/// 440 → "7 h 20 min".
String hoursMin(int m) => '${m ~/ 60} h${m % 60 > 0 ? ' ${m % 60} min' : ''}';

/// "2 h", "Mon", "3 Oct" for lists; [ago] adds " ago" to the short ones.
String since(DateTime t, {bool ago = false}) {
  final d = DateTime.now().difference(t);
  final tail = ago ? ' ago' : '';
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes} min$tail';
  if (d.inHours < 24) return '${d.inHours} h$tail';
  if (d.inDays < 7) return DateFormat('EEE').format(t);
  return DateFormat('d MMM').format(t);
}


/// Home cards that Edit home can order or remove (`layout` from `GET me/home/`, D-87), and their names.
const homeCards = {
  'workout': 'Workout',
  'checkin': 'Check-ins',
  'food': 'Food',
  'progress': 'Progress summary',
  'adherence': 'Weekly adherence',
  'water': 'Water',
  'habits': 'Habits',
  'coming': 'Coming up',
  'supps': 'Supplements',
  'rest_timer': 'Rest timer',
};

extension HomeExtras on HomeData {
  List<String> get layout => [for (final k in (json['layout'] as List? ?? homeCards.keys)) if (homeCards.containsKey('$k')) '$k'];

  /// Something to fill now: setup not finished, today's daily not sent, or the weekly open and not sent.
  bool get checkinPending {
    final c = checkin;
    if (c == null) return false;
    final w = c.weekly;
    return (c.onboarding != null && c.onboarding!['complete'] != true) || (c.form.isNotEmpty && !c.sent) || c.pendingYesterday != null || (w != null && w['open'] == true && w['started'] != false && w['sent'] != true);
  }

  /// The cards shown: the client's layout, with Check-ins put back on top while one is pending, even if it was
  /// removed in Edit home (Probid 2026-11-04: a check-in that is due always shows on Home).
  /// Once today's daily is sent the card stays for the day with its "Sent" row; only Yesterday's row goes
  /// (Probid 25 Dec: "filled sent hai to vahi rehna chahiye, bas yesterday ka chala jae").
  List<String> get shownLayout => layout.contains('checkin') || !(checkinPending || checkinSentToday) ? layout : ['checkin', ...layout];

  /// Today's daily check-in is already sent.
  bool get checkinSentToday {
    final c = checkin;
    return c != null && c.form.isNotEmpty && c.sent;
  }

  /// Workout day id of today (Start workout opens the logger with it).
  int? get dayId => ((json['workout'] as Map?)?['day'] as Map?)?['id'] as int?;

  /// Today's daily check-in: (form id, sent, sent at, questions); null when the coach has no daily form.
  /// [yesterday]: yesterday's is still open and not sent (it can be sent until the end of the next day).
  /// [pendingYesterday]: yesterday's daily, not sent and still open until tonight: its own row on Home (Probid 22 Dec).
  ({String form, bool sent, DateTime? at, int questions, String due, bool yesterday, DateTime? pendingYesterday, Map<String, dynamic>? onboarding, Map<String, dynamic>? weekly})? get checkin {
    final c = json['checkin_today'] as Map?;
    if (c == null) return null;
    return (
      onboarding: (c['onboarding'] as Map?)?.cast<String, dynamic>(),
      weekly: (c['weekly'] as Map?)?.cast<String, dynamic>(),
      form: c['form'] == null ? '' : '${c['form']}',
      sent: c['status'] == 'sent',
      at: _dateOr(c['sent_at']),
      questions: _n(c['questions']).toInt(),
      due: '${c['due'] ?? ''}',
      yesterday: c['is_yesterday'] == true,
      pendingYesterday: c['form'] == null ? null : DateTime.tryParse('${(c['yesterday'] as Map?)?['date']}'),
    );
  }

  /// Weekly adherence, Monday to now: workouts, meals, daily check-ins and habits planned vs done (Probid 2026-11-03).
  /// pct is null when nothing was planned yet.
  ({int done, int planned, int? pct, List<({String key, String label, int done, int planned})> parts}) get adherence {
    final a = json['adherence_week'] as Map?;
    return (
      done: _n(a?['done']).toInt(),
      planned: _n(a?['planned']).toInt(),
      pct: a?['pct'] == null ? null : _n(a?['pct']).toInt(),
      parts: [
        for (final p in (a?['parts'] as List? ?? []).cast<Map>())
          (key: '${p['key']}', label: '${p['label']}', done: _n(p['done']).toInt(), planned: _n(p['planned']).toInt()),
      ],
    );
  }

  /// One Progress tab's numbers (`progress_summary.<key>`: weight, body_fat, muscle, strength); null = no data yet.
  Map<String, dynamic>? summary(String key) => ((json['progress_summary'] as Map?)?[key] as Map?)?.cast<String, dynamic>();

}
