import 'package:twv/core/safe_notifier.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../home/home_model.dart' show clock, dayShort, inNum, litres;
import '../../../app/units.dart';
import '../../../core/live/fresh.dart';
import '../../../core/data/follow_up.dart';

/// Check-ins page (`GET me/checkins/?tab=&before=`): the daily and weekly cards, the numbers on top and
/// past check-ins. Sending, editing and Undo go through the outbox, so they work offline too.
class CheckinsController extends SafeNotifier {
  CheckinsController() {
    // saved anywhere (another page, another device, the coach), or the app back in front: load again (Probid 7 Dec 2026)
    _fresh = Fresh.on(_soon);
    _sent = () {
      if (Services.outbox.pending.value == 0 && _dirty) {
        _dirty = false;
        _soon();
      }
    };
    Services.outbox.pending.addListener(_sent);
    _draftBus.addListener(_draftChanged);
    _formDraftBus.addListener(_formDraftChanged);
    // Something sent from another page (a check-in, a workout, a meal) pings Fresh (every write that went
    // through does), so no outbox listener of its own: that was one more reload per send.
  }

  /// One send pinged the page 5-6 times (outbox answer, "saved" ping, outbox empty, server event) and each one
  /// reloaded it: the page flickered (phone test 25 Dec). Pings now wait for a quiet moment and load once.
  Timer? _later;
  void _soon() {
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 400), load);
  }

  bool _busy = false, _again = false;

  late final StreamSubscription<String> _fresh;

  static const _cacheKey = 'me/checkins';
  late final VoidCallback _sent;
  bool _dirty = false;

  String tab = 'weekly';
  CheckinsData? data;

  /// The day picked on the daily strip (E36); null = the open one (yesterday while unsent, else today).
  /// Shared by every check-ins page, so the daily page opens on the same day.
  static DateTime? pickedDay;

  void pickDay(DateTime d) {
    final t = DateTime.now();
    final today = DateTime(t.year, t.month, t.day);
    pickedDay = DateTime(d.year, d.month, d.day) == today ? null : d;
    switchingDay = true;
    notifyListeners();
    load();
  }

  /// A strip day is loading: the daily card shows a skeleton under the strip (Probid 30 Nov).
  bool switchingDay = false;
  ApiError? error;
  final rows = <CkRow>[];
  bool hasMore = false, _more = false;
  String? _before;

  /// Whole list (not just the loaded page): all, sent, missed. Shown in the Past check-ins header.
  int total = 0, totalSent = 0, totalMissed = 0;

  /// Saved in the outbox, waiting for the network (shown as sent). Shared by every check-ins page.
  static CkRow? queuedDaily, queuedWeekly;

  /// The daily check-in waiting offline, only on the day it is for (another day never shows it as sent).
  static CkRow? queuedDailyOn(DateTime day) {
    final q = queuedDaily;
    return q != null && q.date.year == day.year && q.date.month == day.month && q.date.day == day.day ? q : null;
  }

  /// This week's draft, shared by every check-ins page (a reload or another page never drops it).
  static Map<String, dynamic>? _draft;
  static int? _draftWeek;
  static final _draftBus = ValueNotifier<int>(0);
  void _draftChanged() {
    if (data != null && data!.weekly.week == _draftWeek) {
      data!.weekly.draft = _draft;
      notifyListeners();
    }
  }
  final _details = <String, Map<String, dynamic>>{};

  /// Coach forms with a draft on this phone: request id → questions answered.
  final formDrafts = <String, int>{};
  Future<void> _formDraftChanged() async {
    await _readFormDrafts();
    notifyListeners();
  }

  Future<void> _readFormDrafts() async {
    formDrafts.clear();
    for (final f in data?.forms ?? const <CkSentForm>[]) {
      if (f.filled) continue;
      final d = await Services.cache.read('form:draft:${f.id}');
      final n = d is Map ? (d['answered'] as num?)?.toInt() ?? 0 : 0;
      if (n > 0) formDrafts[f.id] = n;
    }
  }

  /// The coach or admin changed this client's plan / forms / package: reload (tracker 80).
  StreamSubscription? _plan;

  @override
  void dispose() {
    _fresh.cancel();
    Services.outbox.pending.removeListener(_sent);
    _plan?.cancel();
    _later?.cancel();
    _draftBus.removeListener(_draftChanged);
    _formDraftBus.removeListener(_formDraftChanged);
    super.dispose();
  }

  Future<void> start() async {
    _plan ??= Services.realtime.events.where((e) => e.event == 'plan_updated').listen((_) => _soon());
    final c = await Services.cache.read(_cacheKey);
    // the saved page is the open day's (today, or yesterday while unsent): never draw it for a day picked on the
    // strip, or that day's page showed the open day's answers and sent them again (Probid 23 Dec)
    if (c is Map && data == null && pickedDay == null) {
      _take(c.cast<String, dynamic>());
      await _readDraft();
      await _readFormDrafts();
      notifyListeners();
    }
    await load();
  }

  void pickTab(String t) {
    if (t == tab) return;
    tab = t;
    rows.clear();
    hasMore = false;
    notifyListeners();
    load();
  }

  void _take(Map<String, dynamic> j) {
    data = CheckinsData(j);
    if (_draftWeek == data!.weekly.week) data!.weekly.draft = _draft;
    rows
      ..clear()
      ..addAll([for (final r in (j['history'] as List? ?? [])) CkRow(r as Map<String, dynamic>)]);
    hasMore = j['has_more'] == true;
    _before = j['next_before'] as String?;
    final t = (j['history_total'] as Map?) ?? const {};
    total = (t['all'] as num?)?.toInt() ?? rows.length;
    totalSent = (t['sent'] as num?)?.toInt() ?? rows.where((r) => !r.missed).length;
    totalMissed = (t['missed'] as num?)?.toInt() ?? rows.where((r) => r.missed).length;
  }

  Future<void> load() async {
    if (isDisposed) return;
    if (_busy) {
      _again = true; // asked again while loading: once more after this one, never keep the older answer
      return;
    }
    _busy = true;
    final t = tab, day = pickedDay;
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/checkins/', query: {
        'tab': t,
        if (day != null) 'day': DateFormat('yyyy-MM-dd').format(day),
      });
      if (t != tab || day != pickedDay) {
        _again = true; // another tab or day was picked meanwhile: load that one, never draw this answer
        return;
      }
      if (t == 'weekly' && pickedDay == null) unawaited(Services.cache.write(_cacheKey, j));
      _take(j);
      await _readDraft();
      await _readFormDrafts();
      if (data!.daily.sent != null) queuedDaily = null;
      if (data!.weekly.sent != null) queuedWeekly = null;
      error = null;
    } on ApiError catch (e) {
      error = e;
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        unawaited(load());
      }
    }
    switchingDay = false;
    notifyListeners();
  }

  /// Older rows when the list reaches its end.
  Future<void> loadMore() async {
    if (!hasMore || _more || _before == null) return;
    _more = true;
    final t = tab;
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/checkins/', query: {'tab': t, 'before': _before});
      if (t != tab) return;
      rows.addAll([for (final r in (j['history'] as List? ?? [])) CkRow(r as Map<String, dynamic>)]);
      hasMore = j['has_more'] == true;
      _before = j['next_before'] as String?;
      notifyListeners();
    } on ApiError {
      // Try again on the next scroll.
    } finally {
      _more = false;
    }
  }

  /// Answers and photos of one check-in (the past check-in sheet).
  Future<Map<String, dynamic>?> detail(String id) async {
    if (_details.containsKey(id)) return _details[id];
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/submissions/$id/');
      return _details[id] = j;
    } on ApiError {
      return null;
    }
  }

  Map<String, dynamic>? cachedDetail(String id) => _details[id];

  // ─────────────────────────────── Writes

  /// Sends a check-in. Returns the new row (id null while it waits offline).
  /// [day]: the day a daily check-in is for (today, or yesterday while it is still open).
  Future<CkRow> send(CkForm f, Map<String, dynamic> answers, {String note = '', Map<String, Map<String, String>>? photos, DateTime? day}) async {
    final now = DateTime.now();
    final on = day ?? now;
    final mine = answers;
    answers = f.toServer(answers); // weights / sizes back in the coach's unit (D-105)
    final body = {
      'form': f.id,
      'answers': answers,
      if (note.isNotEmpty) 'note': note,
      if (photos != null && photos.isNotEmpty) 'photos': photos,
      'date': ymd(on),
    };
    final r = await Services.outbox.enqueue('POST', 'me/submissions/', body, tag: 'checkin:${f.type}');
    final metrics = _metrics(f, mine, note);
    final row = CkRow({
      'id': r is Map ? r['id'] : null,
      'kind': 'sent',
      'date': ymd(on),
      'sent_at': now.toIso8601String(),
      'week_number': data?.weekly.week,
      'metrics': r is Map ? r['metrics'] : metrics,
      'answers': answers,
      'photos': [
        for (final e in (photos ?? const <String, Map<String, String>>{}).entries)
          for (final p in e.value.entries) {'question': int.tryParse(e.key), 'slot': p.key, 'label': p.key, 'image': p.value},
      ],
      'photo_count': r is Map ? r['photo_count'] : photos?.values.fold<int>(0, (n, m) => n + m.length) ?? 0,
      'reply': '',
      'reviewed': false,
    });
    if (r == null) {
      _dirty = true;
      if (f.type == 'daily') queuedDaily = row;
      if (f.type == 'weekly') queuedWeekly = row;
    } else {
      if (f.type == 'weekly') _details[row.id!] = r as Map<String, dynamic>;
      unawaited(load());
    }
    notifyListeners();
    return row;
  }

  /// Edit answers of today's daily check-in.
  Future<void> edit(CkForm f, String id, Map<String, dynamic> answers, {String note = ''}) async {
    final r = await Services.outbox.enqueue('PATCH', 'me/submissions/$id/', {'answers': f.toServer(answers), 'note': note}, tag: 'checkin:edit');
    final d = data?.daily;
    if (d?.sent != null && d!.sent!.id == id) {
      d.sent!.metrics = _metrics(f, answers, note);
      d.sent!.j['answers'] = answers;
    }
    _details.remove(id);
    if (r == null) {
      _dirty = true;
    } else {
      unawaited(load());
    }
    notifyListeners();
  }

  /// Undo on the "sent" toast.
  Future<void> undo(CkRow row, String type) async {
    if (type == 'daily') queuedDaily = null;
    if (type == 'weekly') queuedWeekly = null;
    if (row.id != null) {
      if (type == 'daily' && data?.daily.sent?.id == row.id) data!.daily.sent = null;
      if (type == 'weekly' && data?.weekly.sent?.id == row.id) data!.weekly.sent = null;
      notifyListeners();
      final r = await Services.outbox.enqueue('DELETE', 'me/submissions/${row.id}/', {}, tag: 'checkin:undo');
      if (r == null) _dirty = true;
    }
    unawaited(load());
  }

  Map<String, dynamic> _metrics(CkForm f, Map<String, dynamic> answers, String note) {
    final m = <String, dynamic>{};
    for (final q in f.questions) {
      final v = answers['${q.id}'];
      if (v is Map && q.type == 'measures') {
        m.addAll(v.cast<String, dynamic>());
        continue;
      }
      if (v == null || q.metric.isEmpty) continue;
      // [answers] are in the client's unit; metrics are kg / cm like the server's
      m[q.metric] = q.metric == 'sleep_hours' && v is String ? double.tryParse(v.split(' ').first) : (v is num && q.type == 'number' ? ((v * q.factor) * 100).round() / 100 : v);
    }
    if (note.isNotEmpty) m['note'] = note;
    return m;
  }

  // ─────────────────────────────── Weekly draft (saved on the phone)

  String _draftKey(int week) => 'checkin:weekly:$week';
  Future<Map<String, dynamic>?> readDraft(int week) async {
    final d = await Services.cache.read(_draftKey(week));
    return d is Map ? d.cast<String, dynamic>() : null;
  }

  Future<void> saveDraft(int week, Map<String, dynamic>? d) async {
    _draft = d;
    _draftWeek = week;
    _draftBus.value++;
    await Services.cache.write(_draftKey(week), d);
  }

  /// Today's unfinished daily check-in, kept on the phone ("Save and continue later", E32).
  static String _dailyKey(DateTime day) => 'daily:draft:${day.year}-${day.month}-${day.day}';
  Future<Map<String, dynamic>?> readDailyDraft(DateTime day) async {
    final d = await Services.cache.read(_dailyKey(day));
    return d is Map ? d.cast<String, dynamic>() : null;
  }

  Future<void> saveDailyDraft(DateTime day, Map<String, dynamic>? d) => Services.cache.write(_dailyKey(day), d);

  /// Reads this week's draft once, before the card is drawn (so it never blinks "Start").
  Future<void> _readDraft() async {
    final w = data?.weekly.week;
    if (w == null || _draftWeek == w) return;
    _draft = await readDraft(w);
    _draftWeek = w;
    if (data?.weekly.week == w) data!.weekly.draft = _draft;
  }
}

/// Drafts of coach forms, kept on the phone by request id. The Check-ins card reads `answered` to show
/// "Draft · 2 of 3 answered" and "Continue form".
Future<Map<String, dynamic>?> formDraft(String id) async {
  final d = await Services.cache.read('form:draft:$id');
  return d is Map ? d.cast<String, dynamic>() : null;
}

final _formDraftBus = ValueNotifier<int>(0);

Future<void> saveFormDraft(String id, Map<String, dynamic>? d) async {
  await Services.cache.write('form:draft:$id', d);
  _formDraftBus.value++;
}

String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

/// "−0.6 kg" / "+0.3 kg" / "No change"
String kgChange(double d, {String zero = 'No change'}) {
  final r = (U.wOf(d) * 10).round() / 10;
  if (r == 0) return zero;
  return '${r < 0 ? '−' : '+'}${r.abs().toStringAsFixed(1)} ${U.w}';
}

/// A weight in kg as the client reads it: "61.2 kg" / "135.0 lb" (D-105).
String kg(double v) => U.wFixed(v);

/// "7 h", "6.5 h"
String hrs(num v) => '${v == v.roundToDouble() ? v.round() : v} h';

String sentStamp(DateTime t) => '${dayShort(t)}, ${clock(t)}';

class CheckinsData {
  CheckinsData(this.j) : daily = CkDaily(j['daily'] as Map<String, dynamic>? ?? {}), weekly = CkWeekly(j['weekly'] as Map<String, dynamic>? ?? {});
  final Map<String, dynamic> j;
  final CkDaily daily;
  final CkWeekly weekly;

  /// Forms the coach sent: waiting ones, then the ones sent in the last two weeks (D-49).
  List<CkSentForm> get forms => [for (final f in (j['forms'] as List? ?? [])) CkSentForm((f as Map).cast<String, dynamic>())];

  Map<String, dynamic>? get _coach => j['coach'] as Map<String, dynamic>?;
  String get coachFirst => (_coach?['first_name'] as String?) ?? 'Your coach';
  String get coachName => (_coach?['name'] as String?) ?? 'Your coach';
  String get coachInitials => (_coach?['initials'] as String?) ?? '';
  String get coachLower => _coach == null ? 'your coach' : coachFirst;

  /// "Aman reads every one · Fat loss · 8 weeks, week 7 of 8"
  String get sub {
    final p = j['program'] as Map<String, dynamic>?;
    final who = '$coachFirst reads every one';
    if (p == null) return who;
    return '$who · ${p['name']}, week ${p['week']} of ${p['weeks']}';
  }

  /// The phone header: short enough for one line on a small phone (E26), without the program's name.
  String get subShort {
    final p = j['program'] as Map<String, dynamic>?;
    final who = '$coachFirst reads every one';
    return p == null ? who : 'Week ${p['week']} of ${p['weeks']} · $who';
  }

  /// The setup questionnaire while it is not finished: {filled, total, later}; null when done (E42).
  Map<String, dynamic>? get onboarding => (j['onboarding'] as Map?)?.cast<String, dynamic>();

  Map<String, dynamic> get _stats => j['stats'] as Map<String, dynamic>? ?? {};
  int get streak => (_stats['streak'] as num?)?.toInt() ?? 0;
  List<(String, String)> cells(bool dailySentNow) {
    final s = streak;
    final due = (_stats['weekly_due'] as num?)?.toInt() ?? 0;
    final ch = _num(_stats['last_change_kg']);
    return [
      ('$s ${s == 1 ? 'day' : 'days'}', 'Daily streak'),
      (due == 0 ? '—' : '${_stats['weekly_on_time']} of $due', 'Weekly on time'),
      (ch == null ? '—' : kgChange(ch, zero: '0.0 ${U.w}'), 'Last weekly change'),
    ];
  }
}

/// A form the coach sent, as a card on Check-ins (boards ClientForm / ClientFormWeb).
class CkSentForm {
  CkSentForm(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get name => '${j['name']}';
  String get from => '${j['from'] ?? 'Your coach'}';
  String get why => '${j['why'] ?? ''}';
  int get count => (j['question_count'] as num?)?.toInt() ?? 0;
  List<String> get chips => [for (final c in (j['chips'] as List? ?? [])) '$c'];
  DateTime? get sentAt => DateTime.tryParse('${j['sent_at']}')?.toLocal();
  DateTime? get dueAt => DateTime.tryParse('${j['due_at']}')?.toLocal();
  DateTime? get filledAt => DateTime.tryParse('${j['filled_at']}')?.toLocal();
  bool get filled => filledAt != null;
}

class CkDaily {
  CkDaily(this.j)
    : form = j['form'] == null ? null : CkForm(j['form'] as Map<String, dynamic>),
      sent = j['sent'] == null ? null : CkRow(j['sent'] as Map<String, dynamic>);
  final Map<String, dynamic> j;
  final CkForm? form;
  CkRow? sent;
  DateTime get date => DateTime.tryParse('${j['date']}') ?? DateTime.now();

  /// Yesterday's check-in is still open (it can be sent until the end of the next day, E27).
  bool get isYesterday => j['is_yesterday'] == true;

  /// Today and yesterday can be sent or edited; older days are view only (E37, like Food).
  bool get editable => j['editable'] != false;

  /// Last week and this week, for the strip on top of the daily card (E36).
  List<CkStripDay> get strip => [for (final x in (j['strip'] as List? ?? [])) CkStripDay(x as Map<String, dynamic>)];
  int? get steps => (j['steps'] as num?)?.toInt();
  int? get waterMl => (j['water_ml'] as num?)?.toInt();
  double? get todayWeight => _num(j['today_weight']);
  double? get lastWeight => _num((j['last_weight'] as Map?)?['kg']);
  DateTime? get lastWeightDate => DateTime.tryParse('${(j['last_weight'] as Map?)?['date']}');
}

class CkStripDay {
  CkStripDay(this.j);
  final Map<String, dynamic> j;
  DateTime get date => DateTime.tryParse('${j['date']}') ?? DateTime.now();
  bool get sent => j['sent'] == true;
  bool get beforeStart => j['before_start'] == true;
}

class CkWeekly {
  CkWeekly(this.j)
    : form = j['form'] == null ? null : CkForm(j['form'] as Map<String, dynamic>),
      sent = j['sent'] == null ? null : CkRow(j['sent'] as Map<String, dynamic>);
  final Map<String, dynamic> j;
  final CkForm? form;
  CkRow? sent;
  Map<String, dynamic>? draft;
  int get week => (j['week'] as num?)?.toInt() ?? 1;
  DateTime get dueAt => (DateTime.tryParse('${j['due_at']}') ?? DateTime.now()).toLocal();

  /// It can be filled only from its due day, for the days the admin set (Probid 29 Dec, default Sunday and Monday);
  /// [late] = after the due day.
  bool get open => j['open'] != false;
  DateTime get opensAt => (DateTime.tryParse('${j['opens_at']}') ?? dueAt).toLocal();
  /// "Sunday or Monday": the days it can be filled.
  String get window => '${j['window'] ?? DateFormat('EEEE').format(dueAt)}';
  /// "Sun, 3 Jan" (+ ", 6:00 pm" when it opens later than midnight), in the business's time zone (server words).
  String get opens => '${j['opens_label'] ?? (opensAt.hour == 0 && opensAt.minute == 0 ? dayShort(opensAt) : '${dayShort(opensAt)}, ${clock(opensAt)}')}';
  /// "Sunday": the due date's day (a plain date, so no time-zone shift)
  String get dayFull => DateFormat('EEEE').format(DateTime.tryParse('${j['due']}') ?? dueAt);
  /// "Sun"
  String get opensDay => '${j['opens_day'] ?? DateFormat('EEE').format(opensAt)}';
  bool get late => j['late'] == true;
  DateTime get closes => DateTime.tryParse('${j['closes']}') ?? dueAt;
  double? get lastWeight => _num(j['last_weight']);
  /// The week's steps a day (Steps habit, else the daily check-ins): a weekly Steps question starts there (D-128).
  int? get stepsAvg => (j['steps_avg'] as num?)?.toInt();

  /// "Sun, 18 Oct, 6:00 pm"
  String get due => '${dayShort(dueAt)}, ${clock(dueAt)}';
}

class CkForm {
  CkForm(this.j) : questions = [for (final q in (j['questions'] as List? ?? [])) CkQ(q as Map<String, dynamic>)];

  /// Answers typed in the client's units, in the units the server keeps each question in (D-105).
  Map<String, dynamic> toServer(Map<String, dynamic> answers) {
    final byId = {for (final q in questions) '${q.id}': q};
    return {for (final e in answers.entries) e.key: byId[e.key]?.toServer(e.value) ?? e.value};
  }
  final Map<String, dynamic> j;
  final List<CkQ> questions;
  String get id => '${j['id']}';
  String get type => '${j['type']}';

  /// The coach's description of this form (builder → Description); empty = nothing shown.
  String get description => '${j['description'] ?? ''}'.trim();
  CkQ? byMetric(String m) => questions.where((q) => q.metric == m).firstOrNull;
}

/// The questions the client is asked now: a follow-up (`settings.show_if`) shows only while its question has the
/// answer it waits for: Yes / No (Probid 30 Nov), a rating under the cut-off or an option picked (D-128);
/// [ans] gives the current answer of a question.
List<CkQ> shownQs(List<CkQ> all, Object? Function(CkQ q) ans) {
  final byUid = {for (final q in all) if (q.uid != null) q.uid!: q};
  bool shows(CkQ q, [int depth = 0]) {
    final p = q.followsUid == null ? null : byUid[q.followsUid];
    if (p == null || identical(p, q) || depth > 9) return true;
    return shows(p, depth + 1) && followShows(q.showIf!, ans(p));
  }

  return [for (final q in all) if (shows(q)) q];
}

/// The shown follow-ups of [parent] in [shown] (they sit inside its card, right under its answer; D-128).
List<CkQ> kidsIn(List<CkQ> shown, CkQ parent) =>
    parent.uid == null ? const [] : [for (final q in shown) if (!identical(q, parent) && q.followsUid == parent.uid) q];

/// [shown] without the follow-ups whose question is shown too: the cards of the page, each holding its own.
List<CkQ> topQs(List<CkQ> shown) {
  final uids = {for (final q in shown) if (q.uid != null) q.uid};
  return [for (final q in shown) if (q.followsUid == null || !uids.contains(q.followsUid)) q];
}

/// The line under a number compared with another (M76, `settings.compare`): "5 kg to lose" for a goal weight
/// against the weight, else "3 cm less than waist". Null until both are answered.
String? compareLine(CkQ q, List<CkQ> all, Object? Function(CkQ q) ans) {
  final other = q.compareUid == null ? null : all.where((x) => x.uid == q.compareUid && !identical(x, q)).firstOrNull;
  if (other == null) return null;
  double? n(Object? v) => double.tryParse('${v ?? ''}'.replaceAll(',', '.'));
  final a = n(ans(q)), b = n(ans(other));
  if (a == null || b == null) return null;
  final d = a * q.factor - b * other.factor;
  final x = ((d.abs() / q.factor) * 10).round() / 10;
  final xs = x == x.roundToDouble() ? '${x.toInt()}' : '$x';
  // Goal weight often has no unit of its own: it takes the unit of the number it is compared with ("8 kg to lose")
  final unit = q.unitLabel ?? other.unitLabel;
  final u = unit == null ? '' : ' $unit';
  if (x == 0) return 'Same as ${other.text.toLowerCase()}';
  final weight = q.metric == 'weight' || other.metric == 'weight' || unit == 'kg' || unit == 'lb';
  if (weight) return d < 0 ? '$xs$u to lose' : '$xs$u to gain';
  return '$xs$u ${d < 0 ? 'less' : 'more'} than ${other.text.toLowerCase()}';
}

class CkQ {
  CkQ(Map<String, dynamic> j) : j = _inClientUnits(j);
  final Map<String, dynamic> j;

  /// A weight or size question is asked in the client's own unit (More → Units & preferences, D-105): its unit,
  /// last answer and limits are turned into kg / lb or cm / in here; [toServer] turns the answer back into the
  /// coach's unit before it is sent, so the server and the coach read it as always.
  static Map<String, dynamic> _inClientUnits(Map<String, dynamic> j) {
    if (j['type'] != 'number') return j;
    final st = ((j['settings'] as Map?) ?? const {}).cast<String, dynamic>();
    final metric = '${j['metric'] ?? ''}';
    final from = st['unit'] as String? ?? (metric == 'weight' ? 'kg' : (metric == 'height' || _lengths.contains(metric) ? 'cm' : null));
    final to = from == 'kg' || from == 'lb' ? U.w : (from == 'cm' || from == 'in' ? U.len : null);
    if (from == null || to == null || to == from) return j;
    final f = _per(from) / _per(to);
    double? cv(Object? v) => v is num ? ((v * f) * 10).round() / 10 : null;
    // the coach's "(kg)" in the question text follows the client's unit too ("Body weight (lb)", PC test 23 Dec)
    final text = '${j['text'] ?? ''}'.replaceAllMapped(RegExp(r'\((kg|kgs|lb|lbs|cm|in|inch|inches)\)', caseSensitive: false), (_) => '($to)');
    return {
      ...j,
      'text': text,
      'settings': {...st, 'unit': to, '_from': from, if (st['min'] is num) 'min': cv(st['min']), if (st['max'] is num) 'max': cv(st['max'])},
      if (j['last'] is num) 'last': cv(j['last']),
    };
  }

  /// kg or cm in one [u].
  static double _per(String u) => switch (u) { 'lb' => 0.45359237, 'in' => 2.54, _ => 1 };

  /// The coach's unit when the client sees another one.
  String? get _from => settings['_from'] as String?;

  /// An answer typed in the client's unit, in the unit the question is kept in on the server.
  Object? toServer(Object? v) => _from == null || v is! num ? v : ((v * _per(unit!) / _per(_from!)) * 100).round() / 100;

  /// A saved answer (coach's unit) in the client's unit.
  Object? fromServer(Object? v) => _from == null || v is! num ? v : ((v * _per(_from!) / _per(unit!)) * 10).round() / 10;
  int get id => (j['id'] as num).toInt();
  String get text => '${j['text']}';
  String get type => '${j['type']}';
  String get help => '${j['help_text'] ?? ''}';
  String get metric => '${j['metric'] ?? ''}';
  String get chip => '${j['chip'] ?? text}';
  bool get required => j['required'] == true;
  /// Choice questions: an "Other" option with her own words, stored as "Other: …".
  bool get allowOther => j['allow_other'] == true;
  /// Short / long answer: the coach's "Tap to add" chips.
  List<String> get suggestions => [for (final o in (j['suggestions'] as List? ?? const [])) '$o'];
  /// Photo question: "No photos this week" is offered.
  bool get allowSkip => j['allow_skip'] != false;

  /// Builder settings (Question.settings, Probid 2026-11-02).
  Map<String, dynamic> get settings => ((j['settings'] as Map?) ?? const {}).cast<String, dynamic>();
  /// A Yes / No question others follow, and the one this follows (shown only when that is Yes).
  String? get uid => settings['uid'] as String?;
  String? get followsUid => (settings['show_if'] as Map?)?['uid'] as String?;
  /// When it shows: {"uid", "is"} / {"uid", "below"} / {"uid", "has"} (D-128).
  Map? get showIf => settings['show_if'] as Map?;
  bool get followsNo => (settings['show_if'] as Map?)?['is'] == 'no';
  /// Number: the unit the coach asks it in ("lb", "in"), else kg / cm by its tag.
  String? get unit => settings['unit'] as String?;
  /// The unit shown next to a number: the coach's, else kg for weight and cm for a body size.
  String? get unitLabel => unit ?? (metric == 'weight' ? 'kg' : (metric == 'height' || _lengths.contains(metric) ? 'cm' : null));
  static const _lengths = {'waist', 'hips', 'chest', 'abdomen', 'neck', 'bicep_l', 'bicep_r', 'thigh_l', 'thigh_r', 'calf_l', 'calf_r'};
  /// One of the question's units in kg / cm.
  double get factor => _per(unit ?? 'kg');
  double? _sn(String k) => (settings[k] as num?)?.toDouble();
  /// Number: typed in a plain box instead of − / +.
  bool get asField => settings['input'] == 'field' || metric == 'steps';
  /// A Steps question: whole steps, filled from the Steps habit (D-128).
  bool get isSteps => metric == 'steps';
  double? get min => _sn('min');
  double? get max => _sn('max');
  double get step => _sn('step') ?? .1;
  /// Number: quick pick chips around [last] (her last answer), [quickStep] apart.
  bool get quick => settings['quick'] == true;
  double get quickStep => _sn('quick_step') ?? step;
  double? get last => (j['last'] as num?)?.toDouble();
  /// Single / multiple: one look chosen from the question itself, never by the coach (Probid 2026-11-02): the
  /// weekly check-in's big boxes, or small chips for 5+ short options with no subtitles (e.g. "6 h", "7 h"…).
  bool get compact =>
      options.length >= 5 && options.every((o) => o.length <= 14) && !options.any((o) => (subOf(o) ?? '').isNotEmpty || iconOf(o) != null || hintOf(o) != null);

  /// An option's look (M76, `settings.opts`, in the options' order): subtitle, icon name, hint once picked, None.
  Map<String, dynamic> metaOf(String o) {
    final i = options.indexOf(o);
    final l = settings['opts'] as List?;
    return i >= 0 && l != null && i < l.length && l[i] is Map ? (l[i] as Map).cast<String, dynamic>() : const {};
  }

  String? subOf(String o) => (metaOf(o)['sub'] as String?) ?? ((settings['subs'] as Map?) ?? const {})[o] as String?;
  String? iconOf(String o) => metaOf(o)['icon'] as String?;

  /// The words shown for an option: the coach's new name for a profile option (Probid 1 Dec), else the option.
  String labelOf(String o) {
    final l = '${metaOf(o)['label'] ?? ''}'.trim();
    return l.isEmpty ? o : l;
  }
  String? hintOf(String o) {
    final h = metaOf(o)['hint'] as String?;
    return h == null || h.isEmpty ? null : h;
  }

  /// Multiple choice: picking it clears the others (the coach's None, else an option named "None…").
  bool isNone(String o) => metaOf(o)['none'] == true || (!options.any((x) => metaOf(x)['none'] == true) && o.toLowerCase().startsWith('none'));
  int? get maxPicks => (settings['max_picks'] as num?)?.toInt();
  int? get minPicks => (settings['min_picks'] as num?)?.toInt();

  /// Number: whole numbers only, the most digits a field takes, and the number it is compared with.
  /// Whole number or decimal, set per question in the builder; Steps are always whole (Probid 23 Dec).
  bool get decimals => settings['decimals'] != false && !isSteps;
  int? get digits => (settings['digits'] as num?)?.toInt();
  String? get compareUid => (settings['compare'] as Map?)?['uid'] as String?;
  String get compareRule => '${(settings['compare'] as Map?)?['rule'] ?? 'any'}';

  /// Date: past (default), future or any; the age limits. Phone: the country code.
  String get when => '${settings['when'] ?? 'past'}';
  bool get dob => settings['dob'] == true || settings['min_age'] != null || settings['max_age'] != null;

  /// "12 Mar 2026" from an ISO date.
  static String dateText(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}');
    if (d == null) return '${iso ?? ''}';
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  int? get minAge => (settings['min_age'] as num?)?.toInt();
  int? get maxAge => (settings['max_age'] as num?)?.toInt();
  String get cc => '${settings['cc'] ?? '+91'}';
  List<String> get options => type == 'yes_no' ? const ['Yes', 'No'] : [for (final o in (j['options'] as List? ?? [])) '$o'];
  /// Date range (Probid 30 Nov): the answer is {from, to}. [dob]: a date of birth, with the age limits.
  bool get isRange => settings['mode'] == 'range';

  /// Scale (Probid 30 Nov: own scales): from 1 (or 0) to 5, 7 or 10, a word at each end.
  int get scaleFrom => (settings['from'] as num?)?.toInt() ?? 1;
  int get scaleTo => (settings['to'] as num?)?.toInt() ?? 5;
  int get scalePoints => scaleTo - scaleFrom + 1;
  String get scaleLow => '${settings['low'] ?? ''}';
  String get scaleHigh => '${settings['high'] ?? ''}';

  /// One word per point: the coach's labels (1–5), else the end words on the first and last point.
  List<String> get labels {
    final l = [for (final o in (j['scale_labels'] as List? ?? [])) '$o'];
    if (l.length == scalePoints) return l;
    return [for (var i = 0; i < scalePoints; i++) i == 0 ? scaleLow : (i == scalePoints - 1 ? scaleHigh : '')];
  }

  /// The "Body measurements" step of photo weeks (`type == 'measures'`): one row per measurement the coach tracks,
  /// each {key, label, unit, last, last_date}.
  List<Map<String, dynamic>> get measures => [for (final m in (j['measures'] as List? ?? const [])) (m as Map).cast<String, dynamic>()];

  /// A photo question: the photos it asks for ("Front", "Side", "Back" unless the coach named them).
  List<String> get slots => options.isEmpty ? const ['Front', 'Side', 'Back'] : options;

  /// A scale answer (1 to 5), or null when the stored value is not one.
  int? scaleOf(Object? v) => v is num && v >= scaleFrom && v <= scaleTo && v == v.roundToDouble() ? v.toInt() : null;

  bool get isChoice => type == 'single' || type == 'dropdown' || type == 'yes_no';

  /// An answer as text: "4 / 5 · Good", "71.6 kg", "Yes, all week".
  String? show(Object? v, {bool short = false}) {
    if (v == null || v == '' || (v is List && v.isEmpty)) return null;
    if (type == 'scale' && scaleOf(v) != null) {
      final l = labels[scaleOf(v)! - scaleFrom];
      return short && l.isNotEmpty ? l : '${scaleOf(v)} / $scaleTo${l.isEmpty ? '' : ' · $l'}';
    }
    if (metric == 'weight' && v is num) return kg(v.toDouble() * _per(_from ?? unit ?? 'kg'));
    if (type == 'measures' && v is Map) {
      if (v.isEmpty) return null;
      final names = {for (final m in measures) m['key']: m};
      final picked = v['_unit'] as String?; // the client switched the card to cm / in
      String one(MapEntry e) {
        final m = names[e.key];
        final n = (e.value as num).toDouble();
        final unit = picked ?? m?['unit'] ?? '';
        return '${m?['label'] ?? e.key} ${n == n.roundToDouble() ? n.toInt() : n}${unit == '%' ? '%' : ' $unit'}'.trim();
      }
      final all = v.entries.where((e) => e.key != '_unit').toList();
      if (all.isEmpty) return null;
      return short && all.length > 2 ? '${all.length} measured' : all.map(one).join(', ');
    }
    if (type == 'date' && v is Map) return '${CkQ.dateText(v['from'])} – ${CkQ.dateText(v['to'])}';
    if (type == 'date') return CkQ.dateText(v);
    if (type == 'yes_no' && v is bool) return v ? 'Yes' : 'No';
    if (v is List) return v.join(', ');
    // a number never shows a stray ".0" (steps came back as 8500.0); a whole-number question shows no decimals
    if (type == 'number' && v is num && (!decimals || v == v.roundToDouble())) return '${v.round()}';
    return '$v';
  }
}

class CkRow {
  CkRow(this.j) : metrics = (j['metrics'] as Map?)?.cast<String, dynamic>() ?? {};
  final Map<String, dynamic> j;
  Map<String, dynamic> metrics;
  String? get id => j['id'] as String?;
  bool get missed => j['kind'] == 'missed';
  DateTime get date => DateTime.tryParse('${j['date']}') ?? DateTime.now();
  DateTime? get sentAt => DateTime.tryParse('${j['sent_at']}')?.toLocal();
  int? get week => (j['week_number'] as num?)?.toInt();
  bool get reviewed => j['reviewed'] == true;
  String get reply => '${j['reply'] ?? ''}';
  DateTime? get reviewedAt => DateTime.tryParse('${j['reviewed_at']}')?.toLocal();
  int get photos => (j['photo_count'] as num?)?.toInt() ?? photoList.length;

  /// Every answer by question id (today's daily, this week's weekly).
  Map<String, dynamic> get answers => (j['answers'] as Map?)?.cast<String, dynamic>() ?? const {};

  /// [{question, slot, label, image}]: image is a link, or a data URL while it waits offline.
  List<Map<String, dynamic>> get photoList => [for (final p in (j['photos'] as List? ?? [])) (p as Map).cast<String, dynamic>()];

  /// (label, link or data URL) for the photo thumbnails.
  List<(String, String)> get thumbs => [for (final p in photoList) ('${p['label'] ?? p['slot'] ?? 'Photo'}', '${p['image'] ?? ''}')];
  double? get weight => _num(metrics['weight']);
  double? get change => _num(j['change_kg']);
  int get changeWeeks => (j['change_weeks'] as num?)?.toInt() ?? 1;
  int? get steps => (j['steps'] as num?)?.toInt();
  int? get waterMl => (j['water_ml'] as num?)?.toInt();
  String get reminder => '${j['reminder'] ?? '9:00 pm'}';
  bool get waiting => !missed && !reviewed;

  /// Weekly row: Weight, Change, Workouts, Meals on plan.
  List<(String, String)> get weekCells {
    final wd = j['workouts_done'], wp = j['workouts_planned'], mp = j['meals_pct'];
    return [
      (weight == null ? '—' : kg(weight!), 'Weight'),
      (change == null ? '—' : kgChange(change!), changeWeeks > 1 ? 'In $changeWeeks weeks' : 'Change'),
      (wp == null || wp == 0 ? '—' : '$wd / $wp', 'Workouts'),
      (mp == null ? '—' : '$mp%', 'Meals on plan'),
    ];
  }

  String get stepsText => steps == null ? '—' : inNum(steps!);
  String get waterText => waterMl == null ? '—' : litres(waterMl!);
}
