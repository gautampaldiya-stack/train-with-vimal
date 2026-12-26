import 'package:twv/core/safe_notifier.dart';
import 'dart:async';

import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../home/home_model.dart' show clock, inNum;
import '../../../core/live/fresh.dart';

/// Food tab (`GET me/food/?date=`): the day's ring and macros, the plan's meals, the food log, water and the
/// week. Every write goes through the outbox, so it works offline; the screen changes at once.
class FoodController extends SafeNotifier {
  FoodController() {
    // saved anywhere (another page, another device, the coach), or the app back in front: load again (Probid 7 Dec 2026)
    _fresh = Fresh.on(load);
    // a food added offline on Log food (or sent since): show the waiting ones with their badge, drop the sent ones
    Services.outbox.waiting.addListener(_waitingChanged);
    // Something sent from another page (Log food, Home): show it here too.
    _results = Services.outbox.results.listen((r) {
      if (data == null) return;
      if (!r.tag.startsWith('food:day')) {
        if (r.error == null) load();
        return;
      }
      // A meal write saved offline went through later (or was refused): show the server's day now. Before, a late
      // answer was dropped and the screen kept an older day (Probid's phone test, 2026-10-30: Curd stayed "Not logged
      // yet" after the phone was back online).
      if (!r.late) return; // the write that queued it is still waiting and handles the answer itself
      final j = r.data;
      if (r.error == null && j is Map && DateUtils0.same(DateTime.parse('${j['date']}'), day)) {
        _apply(j.cast<String, dynamic>());
      } else {
        load();
      }
    });
  }

  late final StreamSubscription<String> _fresh;

  static const _cacheKey = 'me/food';
  late final StreamSubscription _results;

  FoodDay? data;
  ApiError? error;
  DateTime? _day; // null = today
  String tab = 'plan';
  int? weekSel; // bar picked in "This week" (index 0–6); null = today
  int _seq = 0;

  /// Days seen or fetched ahead in this visit (ymd → the API day): a strip tap shows one at once and refreshes it
  /// in the background; [switching] = a day not loaded yet is coming (the page shows a skeleton, Probid 30 Nov).
  final Map<String, Map<String, dynamic>> _days = {};
  bool switching = false;

  DateTime get day => _day ?? today;

  /// The days next to [d] load quietly, so the next strip tap is instant.
  void _prefetch(DateTime d) {
    for (final x in [d.subtract(const Duration(days: 1)), d.add(const Duration(days: 1))]) {
      if (x.isAfter(today) || _days.containsKey(ymd(x))) continue;
      Services.api.get<Map<String, dynamic>>('me/food/', query: {'date': ymd(x)}).then((j) => _days[ymd(x)] ??= j).catchError((_) => <String, dynamic>{});
    }
  }

  /// Opens on [d] instead of today (Log food for yesterday), before [start].
  void startOn(DateTime d) => _day = DateUtils0.dateOnly(d);
  DateTime get today => DateUtils0.dateOnly(DateTime.now());

  /// The coach or admin changed this client's plan / forms / package: reload (tracker 80).
  StreamSubscription? _plan;

  void _waitingChanged() {
    final d = data;
    if (d == null || isDisposed) return;
    data = _mk(d.j);
    notifyListeners();
  }

  @override
  void dispose() {
    _fresh.cancel();
    Services.outbox.waiting.removeListener(_waitingChanged);
    _results.cancel();
    _plan?.cancel();
    super.dispose();
  }

  Future<void> start() async {
    _plan ??= Services.realtime.events.where((e) => e.event == 'plan_updated').listen((_) => load());
    final c = await Services.cache.read(_cacheKey);
    if (c is Map && data == null) {
      final d = _mk(c.cast<String, dynamic>());
      if (DateUtils0.same(d.date, today)) {
        data = d;
        notifyListeners();
      }
    }
    await load();
  }

  /// The server's day, unless meal writes made on the phone are still waiting to go: then the screen keeps
  /// showing them (a reload while offline brought the old day back and the tap looked lost).
  Future<void> _apply(Map<String, dynamic> j) async {
    if (data != null && await Services.outbox.hasPending('food:day')) return;
    if (DateUtils0.same(DateTime.parse('${j['date']}'), today)) unawaited(Services.cache.write(_cacheKey, j));
    data = _mk(j);
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    final n = ++_seq;
    final d = day;
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/food/', query: {'date': ymd(d)});
      if (n != _seq) return;
      if (DateUtils0.same(d, today) && data != null && DateUtils0.same(data!.date, d) && await Services.outbox.hasPending('food:day')) return;
      if (DateUtils0.same(d, today)) unawaited(Services.cache.write(_cacheKey, j));
      data = _mk(j);
      _days[ymd(d)] = j;
      error = null;
      _prefetch(d);
    } on ApiError catch (e) {
      if (n != _seq) return;
      error = e;
    }
    switching = false;
    notifyListeners();
  }

  /// The server's day plus the foods added on this phone that still wait to be sent (offline): they show in their
  /// meal with a "Saved offline" badge and count in the ring until the server has them (Probid 7 Dec 2026).
  FoodDay _mk(Map<String, dynamic> j) {
    final d = FoodDay(j);
    final on = '${j['date']}'.length >= 10 ? '${j['date']}'.substring(0, 10) : ymd(today);
    // entries deleted on this phone whose delete still waits: keep them gone
    final gone = {
      for (final w in Services.outbox.waiting.value)
        if (w.method == 'DELETE' && w.path.startsWith('me/food-log/')) w.path.split('/').where((x) => x.isNotEmpty).last,
    };
    if (gone.isNotEmpty) d.log.removeWhere((e) => gone.contains(e.id));
    for (final w in Services.outbox.waiting.value) {
      if (w.method != 'POST' || w.path != 'me/food-log/' || (w.day ?? ymd(today)) != on) continue;
      final p = w.data['preview'];
      if (p is! Map) continue;
      final id = 'local-${w.id}';
      if (d.log.any((e) => e.id == id)) continue;
      d.log.add(FEntry({
        ...p.cast<String, dynamic>(),
        'id': id,
        'meal_name': w.data['meal_name'],
        'time': w.data['logged_at'],
        'other_time': w.data['other_time'] == true,
        'reason': w.data['reason'] ?? '',
        'food': w.data['food'],
      }));
    }
    return d;
  }

  void pick(DateTime d) {
    if (data != null) _days[ymd(data!.date)] = data!.j;
    _day = DateUtils0.same(d, today) ? null : d;
    weekSel = null;
    final seen = _days[ymd(day)];
    if (seen != null) data = _mk(seen);
    switching = seen == null;
    notifyListeners();
    load();
  }

  void pickTab(String t) {
    tab = t;
    notifyListeners();
  }

  void pickWeek(int i) {
    weekSel = i;
    notifyListeners();
  }

  // ─────────────────────────────── Writes

  /// A meal action (`eat`, `unlog`, `skip`, `unskip`, `item`, `portions`, `swap`, `photo`, `photo_add`). The server answers with the whole day.
  Future<void> meal(FMeal m, String op, [Map<String, dynamic> body = const {}]) async {
    final d = data!;
    // Show it at once; the server's answer replaces it.
    if (op == 'eat') {
      m.j['status'] = 'logged';
      m.j['logged_at'] ??= DateTime.now().toUtc().toIso8601String();
      if (body['photo'] != null) m.j['photos'] = [body['photo']];
      final all = m.items.every((i) => i.state == 'skipped');
      for (final i in m.items) {
        if (all || i.state != 'skipped') i.j['state'] = 'eaten';
      }
    } else if (op == 'unlog' || op == 'unskip') {
      m.j['status'] = '';
      m.j['logged_at'] = null;
      m.j['photos'] = <String>[];
      for (final i in m.items) {
        i.j['state'] = '';
      }
    } else if (op == 'skip') {
      m.j['status'] = 'skipped';
      for (final i in m.items) {
        i.j['state'] = 'skipped';
      }
    } else if (op == 'item') {
      final it = m.items.where((i) => i.item == body['item']).firstOrNull;
      if (it != null) it.j['state'] = switch (body['action']) { 'eat' => 'eaten', 'skip' => 'skipped', _ => '' };
      final st = m.items.map((i) => i.state).toList();
      m.j['status'] = st.any((s) => s.isEmpty) ? '' : (st.contains('eaten') ? 'logged' : 'skipped');
      if (st.contains('eaten')) m.j['logged_at'] ??= DateTime.now().toUtc().toIso8601String();
    } else if (op == 'photo') {
      m.j['photos'] = body['photo'] == null ? <String>[] : [body['photo']];
    } else if (op == 'photo_add') {
      m.j['photos'] = [...m.photos, body['photo']];
    }
    d.relog(m);
    notifyListeners();
    try {
      final r = await Services.outbox.enqueue('POST', 'me/food/meals/${m.id}/$op/', {...body, 'date': ymd(d.date)}, tag: 'food:day:$op');
      if (r is Map && DateUtils0.same(DateTime.parse('${r['date']}'), day)) {
        await _apply(r.cast<String, dynamic>());
      } else if (r == null && DateUtils0.same(d.date, today)) {
        // Saved for later: keep what the screen shows when the app opens again offline.
        unawaited(Services.cache.write(_cacheKey, d.j));
      }
    } on ApiError {
      await load(); // the server said no: show its day again
      rethrow;
    }
  }

  Future<void> water(int ml) async {
    final d = data!;
    d.j['water'] = {...(d.j['water'] as Map? ?? {}), 'ml': (d.waterMl + ml).clamp(0, 10000)};
    notifyListeners();
    try {
      await Services.outbox.enqueue('POST', 'me/food-log/water/', {'ml': ml, 'date': ymd(d.date)}, tag: 'food:day:water');
    } on ApiError {
      await load();
    }
  }

  /// The water sheet's value: the day's total, not a step.
  Future<void> setWater(int total) async {
    final d = data!;
    d.j['water'] = {...(d.j['water'] as Map? ?? {}), 'ml': total.clamp(0, 10000)};
    notifyListeners();
    try {
      await Services.outbox.enqueue('POST', 'me/food-log/water/', {'total': total, 'date': ymd(d.date)}, tag: 'food:day:water');
    } on ApiError {
      await load();
      rethrow;
    }
  }

  /// Water card → History: this week and the [weeks]-1 before it.
  Future<Map<String, dynamic>> waterHistory({int weeks = 4}) => Services.api.get<Map<String, dynamic>>('me/food-log/water-history/?weeks=$weeks');

  /// Removes one food-log entry (Delete entry). Returns it, for Undo.
  Future<FEntry?> deleteEntry(FEntry e) async {
    data!.log.remove(e);
    data!.relog();
    notifyListeners();
    if (e.id.startsWith('local-')) {
      // added offline and not sent yet: just take it out of the queue
      await Services.outbox.discard(int.tryParse(e.id.substring(6)) ?? -1);
      return e;
    }
    try {
      await Services.outbox.enqueue('DELETE', 'me/food-log/${e.id}/', {}, tag: 'food:day:delete');
    } on ApiError {
      // Already gone.
    }
    await load();
    return e;
  }

  /// Edit portion on a food added outside the plan: its new amount in its own unit.
  Future<void> editEntry(FEntry e, double q) async {
    await Services.outbox.enqueue('PATCH', 'me/food-log/${e.id}/', {'quantity': q}, tag: 'food:day:entry');
    await load();
  }

  /// Puts a deleted entry back (Undo).
  Future<void> restore(FEntry e) async {
    await Services.outbox.enqueue('POST', 'me/food-log/', e.again(), tag: 'food:day:restore');
    await load();
  }

  /// Copy yesterday: the server's answer (`copied`, `ids`, `meals`) for Undo; null when it waits offline.
  Future<Map<String, dynamic>?> copyYesterday() async {
    final r = await Services.outbox.enqueue('POST', 'me/food-log/copy-yesterday/', {}, tag: 'food:day:copy');
    await load();
    return r is Map ? r.cast<String, dynamic>() : null;
  }

  /// Undo of Copy yesterday.
  Future<void> undoCopy(Map<String, dynamic> copy) async {
    await Services.outbox.enqueue('POST', 'me/food-log/undo-copy/', {'ids': copy['ids'] ?? [], 'meals': copy['meals'] ?? []}, tag: 'food:day:uncopy');
    await load();
  }

  /// The swap sheet's options for one planned food.
  Future<Map<String, dynamic>> swaps(int item) => Services.api.get<Map<String, dynamic>>('me/food/items/$item/swaps/');
}

/// Date helpers without the Material import.
class DateUtils0 {
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  static bool same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

double _n(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);

/// "Fri, 9 Oct"
String fdDay(DateTime d) => DateFormat('EEE, d MMM').format(d);
const fdWd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "60 g" · "1 scoop" · "10 pieces" · "2 medium" · "1.5 katori"
String amtOf(String unit, double q) {
  final qs = q == q.roundToDouble() ? '${q.round()}' : '${(q * 10).round() / 10}';
  if (unit == 'g' || unit.isEmpty) return '${q.round()} g';
  if (unit == 'serving') return q == 1 ? '1 entry' : '$qs entries';
  final w = unit.replaceFirst(RegExp(r'^1 '), '');
  const pl = {'piece': 'pieces', 'scoop': 'scoops', 'plate': 'plates', 'bowl': 'bowls', 'slice': 'slices', 'glass': 'glasses', 'egg white': 'egg whites', 'cube': 'cubes', 'cup': 'cups', 'katori': 'katoris', 'handful': 'handfuls', 'tbsp': 'tbsp', 'tsp': 'tsp', 'roti': 'rotis', 'chapati': 'chapatis', 'idli': 'idlis', 'dosa': 'dosas', 'biscuit': 'biscuits', 'spoon': 'spoons', 'tablespoon': 'tablespoons', 'teaspoon': 'teaspoons', 'small bowl': 'small bowls', 'medium bowl': 'medium bowls', 'large bowl': 'large bowls'};
  return '$qs ${q == 1 ? w : pl[w] ?? w}';
}

/// "450 kcal · 32 g P · 71 g C · 6 g F"
String mline(num kcal, num p, num c, num f) => '${inNum(kcal)} kcal · ${p.round()} g P · ${c.round()} g C · ${f.round()} g F';

class FoodDay {
  FoodDay(this.j)
    : meals = [for (final m in (j['meals'] as List? ?? [])) FMeal(m as Map<String, dynamic>)],
      log = [for (final e in (j['log'] as List? ?? [])) FEntry(e as Map<String, dynamic>)],
      week = [for (final w in (j['week'] as List? ?? [])) (w as Map).cast<String, dynamic>()] {
    _log0 = _sumLog();
    for (final m in meals) {
      m.j['status'] ??= m.j['pill'] == 'logged' ? 'logged' : (m.j['pill'] == 'skipped' ? 'skipped' : '');
    }
  }
  final Map<String, dynamic> j;
  final List<FMeal> meals;
  final List<FEntry> log;
  final List<Map<String, dynamic>> week;

  DateTime get date => DateTime.tryParse('${j['date']}') ?? DateTime.now();
  bool get isToday => j['today'] == true;

  /// Yesterday: a missed meal can still be logged (Probid A8); older days only read.
  bool get isYesterday => DateUtils0.same(date, DateUtils0.dateOnly(DateTime.now()).subtract(const Duration(days: 1)));

  /// The week strip's days: last week and this week (Probid A8), each with done (all meals logged).
  List<Map<String, dynamic>> get strip => [for (final w in (j['strip'] as List? ?? [])) (w as Map).cast<String, dynamic>()];
  String get coach => '${j['coach'] ?? ''}'.isEmpty ? 'your coach' : '${j['coach']}';
  Map<String, dynamic>? get plan => j['plan'] as Map<String, dynamic>?;
  bool get hasPlan => plan != null;

  /// No plan yet but one is assigned for later (AK 7): "Your plan starts Mon, 21 Dec".
  ({String name, DateTime starts})? get planStarts {
    final p = (j['plan_starts'] as Map?);
    final d = p == null ? null : DateTime.tryParse('${p['start_date']}');
    return d == null ? null : (name: '${p!['name']}', starts: d);
  }
  bool get allowSwaps => plan?['allow_swaps'] == true;

  /// Target: kcal, protein, carbs, fat.
  List<double> get target => [_n(plan?['kcal']), _n(plan?['protein']), _n(plan?['carbs']), _n(plan?['fat'])];

  /// Eaten so far: kcal, protein, carbs, fat. The server's day total (worked out from the unrounded entries,
  /// Phase 1 / D-82) plus whatever changed in the log on the phone since then (eat / undo before the server answers).
  /// Adding the rounded rows again would drift by a few kcal over a day.
  List<double> get eaten {
    final now = _sumLog(), m = j['macros'] as Map?;
    if (m == null) return now;
    final base = [_n(m['kcal']), _n(m['protein']), _n(m['carbs']), _n(m['fat'])];
    return [for (var i = 0; i < 4; i++) base[i] + (now[i] - _log0[i])];
  }

  late final List<double> _log0;

  List<double> _sumLog() {
    final t = [0.0, 0.0, 0.0, 0.0];
    for (final e in log) {
      t[0] += _n(e.j['kcal']);
      t[1] += e.protein;
      t[2] += e.carbs;
      t[3] += e.fat;
    }
    return t;
  }

  /// Every planned meal added up (a future day shows this).
  List<double> get planned {
    final t = [0.0, 0.0, 0.0, 0.0];
    for (final m in meals) {
      t[0] += m.kcal;
      t[1] += m.protein;
      t[2] += m.carbs;
      t[3] += m.fat;
    }
    return t;
  }

  int get waterMl => _n((j['water'] as Map?)?['ml']).round();
  /// Foods logged yesterday: Copy yesterday is off when there is nothing to copy.
  int get yesterdayLogged => _n(j['yesterday_logged'] ?? 1).toInt();
  int get waterGoal => _n((j['water'] as Map?)?['goal_ml']).round().clamp(250, 10000);

  /// The coach gave a water habit (A10); without one the card only says so.
  bool get waterAssigned => (j['water'] as Map?)?['assigned'] != false;

  /// Recomputes the log rows of plan meals after a local change (eat / undo / skip before the server answers):
  /// [changed] gets one row for every food marked eaten; other meals only get rows when logged without any.
  void relog([FMeal? changed]) {
    for (final m in meals) {
      final has = log.any((e) => e.meal == m.id && e.fromPlan);
      if (m == changed) {
        log.removeWhere((e) => e.meal == m.id && e.fromPlan);
      } else if (has || !m.logged) {
        continue;
      }
      for (final it in m.eatenItems) {
        log.add(FEntry({
          'id': 'local-${m.id}-${it.item}',
          'time': m.j['logged_at'],
          'meal_name': m.name,
          'meal': m.id,
          'name': it.name,
          'quantity': it.quantity,
          'unit': it.unit,
          'kcal': it.j['kcal'],
          'protein': it.protein,
          'carbs': it.carbs,
          'fat': it.fat,
          'source': 'plan',
          'photo': m.photo,
          'swapped_from': it.swappedFrom,
        }));
      }
    }
  }
}

class FMeal {
  FMeal(this.j) : items = [for (final i in (j['items'] as List? ?? [])) FItem(i as Map<String, dynamic>)] {
    _items0 = _sumItems();
    _eaten0;
  }
  final Map<String, dynamic> j;
  final List<FItem> items;
  late final List<double> _items0;
  int get id => (j['id'] as num).toInt();
  String get name => '${j['name']}';
  String get timeRaw => '${j['time']}';
  bool get logged => j['status'] == 'logged';
  bool get skipped => j['status'] == 'skipped';
  bool get open => !logged && !skipped;


  /// Meal total: the server's (from the unrounded item values, D-82) plus any change made on the phone since.
  List<double> get _total {
    final now = _sumItems();
    final base = [j['kcal'], j['protein'], j['carbs'], j['fat']];
    return [for (var i = 0; i < 4; i++) base[i] == null ? now[i] : _n(base[i]) + (now[i] - _items0[i])];
  }

  List<double> _sumItems() {
    final t = [0.0, 0.0, 0.0, 0.0];
    for (final i in items) {
      t[0] += _n(i.j['kcal']);
      t[1] += i.protein;
      t[2] += i.carbs;
      t[3] += i.fat;
    }
    return t;
  }

  int get kcal => _total[0].round();
  double get protein => _total[1];
  double get carbs => _total[2];
  double get fat => _total[3];
  DateTime? get loggedAt => DateTime.tryParse('${j['logged_at']}')?.toLocal();
  /// Up to 4 pictures of the meal (Phase 3); the first one is [photo].
  List<String> get photos => [
    for (final p in (j['photos'] as List? ?? [if (j['photo'] != null) j['photo']]))
      if ('${p ?? ''}'.isNotEmpty) '$p',
  ];
  String? get photo => photos.firstOrNull;

  /// The foods she ate: those marked eaten (a logged meal from before foods had their own state: all but skipped ones).
  List<FItem> get eatenItems => [
    for (final i in items)
      if (i.state == 'eaten' || (logged && i.state.isEmpty)) i,
  ];
  bool get anyEaten => eatenItems.isNotEmpty;
  bool get partly => open && items.any((i) => i.state.isNotEmpty);

  /// What she ate of this meal: the server's `eaten` (from the unrounded entries) when nothing changed since,
  /// else the eaten foods added up on the phone.
  List<double> get eaten {
    final t = [0.0, 0.0, 0.0, 0.0];
    for (final i in eatenItems) {
      t[0] += _n(i.j['kcal']);
      t[1] += i.protein;
      t[2] += i.carbs;
      t[3] += i.fat;
    }
    final e = j['eaten'] as Map?;
    if (e == null || !_sameEaten) return t;
    return [_n(e['kcal']), _n(e['protein']), _n(e['carbs']), _n(e['fat'])];
  }

  /// What the coach assigned for this meal (planned portions, no swap): the "of" in "ate 446 of 259 kcal".
  int get assignedKcal => (j['assigned'] as Map?)?['kcal'] is num ? ((j['assigned'] as Map)['kcal'] as num).round() : kcal;

  late final String _eaten0 = _eatenKey();
  String _eatenKey() => [for (final i in eatenItems) '${i.item}:${i.j['kcal']}'].join(',');
  bool get _sameEaten => _eatenKey() == _eaten0;
  bool get canSwap => items.any((i) => i.swaps > 0);
  String get foods => items.map((i) => i.name).join(', ');
  String get line => mline(kcal, protein, carbs, fat);
}

class FItem {
  FItem(this.j);
  final Map<String, dynamic> j;
  int get item => (j['item'] as num).toInt();
  String get food => '${j['food']}';
  String get name => '${j['name']}';
  double get quantity => _n(j['quantity']);
  double get plannedQuantity => _n(j['planned_quantity']);
  String get unit => '${j['unit'] ?? 'g'}';
  double get grams => _n(j['grams']);
  int get kcal => _n(j['kcal']).round();
  /// Unrounded kcal, for sums that are rounded once (2 foods of 155.4 = 311, not 310).
  double get kcalExact => j['kcal_exact'] == null ? _n(j['kcal']) : _n(j['kcal_exact']);
  double get protein => _n(j['protein']);
  double get carbs => _n(j['carbs']);
  double get fat => _n(j['fat']);
  String get swappedFrom => '${j['swapped_from'] ?? ''}';
  int get swaps => (j['swaps'] as num?)?.toInt() ?? 0;
  String get amount => amtOf(unit, quantity);

  /// This food today: `eaten`, `skipped` or "" (not logged yet).
  String get state => '${j['state'] ?? ''}';

  /// Today's portion is not the planned one (Edit portions); Set to default puts it back.
  bool get edited => j['edited'] == true;

  /// kcal, protein, carbs, fat for [q] of this food's unit.
  List<double> at(double q) {
    final k = quantity > 0 ? q / quantity : 0.0;
    return [kcal * k, protein * k, carbs * k, fat * k];
  }
}

class FEntry {
  FEntry(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  DateTime get time => (DateTime.tryParse('${j['time']}') ?? DateTime.now()).toLocal();
  String get mealName => '${j['meal_name']}';
  int? get meal => (j['meal'] as num?)?.toInt();
  String get name => '${j['name']}';
  double get quantity => _n(j['quantity']);
  String get unit => '${j['unit'] ?? 'g'}';
  int get kcal => _n(j['kcal']).round();
  double get protein => _n(j['protein']);
  double get carbs => _n(j['carbs']);
  double get fat => _n(j['fat']);
  String get source => '${j['source']}';
  bool get fromPlan => source == 'plan';

  /// Log food → Add to → Other time: eaten outside the meal times; [mealName] is the name the client gave.
  bool get otherTime => j['other_time'] == true;
  String get reason => '${j['reason'] ?? ''}';
  String? get photo => (j['photo'] as String?)?.isEmpty ?? true ? null : j['photo'] as String;
  String get swappedFrom => '${j['swapped_from'] ?? ''}';
  String get amount => amtOf(unit, quantity);

  /// Numbers at [q] of its own unit, scaled from what was logged (never the food's default).
  List<double> at(double q) {
    final k = quantity > 0 ? q / quantity : 0.0;
    return [_n(j['kcal']) * k, protein * k, carbs * k, fat * k];
  }

  /// The body that logs this entry again (Undo of Delete entry).
  Map<String, dynamic> again() => {
    ...(j['food'] != null
        ? {'meal_name': mealName, 'food': j['food'], 'quantity': quantity, 'unit_name': unit, 'off_plan': source == 'off_plan', 'reason': reason}
        : {'meal_name': mealName, 'name': name, 'kcal': kcal, 'protein': protein, 'carbs': carbs, 'fat': fat, 'off_plan': source == 'off_plan', 'reason': reason}),
    if (otherTime) ...{'other_time': true, 'logged_at': time.toUtc().toIso8601String()},
  };
}

/// "8:10 am"
String fdClock(DateTime t) => clock(t);
