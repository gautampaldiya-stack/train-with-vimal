import 'package:twv/core/safe_notifier.dart';
import 'dart:async';

import 'package:flutter/material.dart' show DateUtils;
import 'package:intl/intl.dart';

import '../../../app/services.dart';
import '../../../app/units.dart';
import '../../../core/api/api_error.dart';
import '../home/home_model.dart';
import '../../../core/live/fresh.dart';

/// Data of the Train tab (`GET me/train/`): the week, today's workout with targets, last time and
/// PRs, and the workout that is running. Kept in the read cache so the tab opens offline.
class TrainController extends SafeNotifier {
  TrainController() {
    // saved anywhere (another page, another device, the coach), or the app back in front: load again (Probid 7 Dec 2026)
    _fresh = Fresh.on(load);
    _sub = Services.realtime.events.where((e) => _reloadOn.contains(e.event)).listen((_) => load());
    Services.outbox.pending.addListener(_sent);
  }

  late final StreamSubscription<String> _fresh;

  /// Workout saves waiting in the outbox reached the server: reload so the tab shows them.
  int _pending = Services.outbox.pending.value;
  void _sent() {
    final p = Services.outbox.pending.value;
    if (p == 0 && _pending > 0) load();
    _pending = p;
  }

  static const cacheKey = 'me/train';
  static const _reloadOn = {'plan_updated', 'program_assigned', 'session_booked'};
  StreamSubscription? _sub;

  TrainData? data;
  ApiError? error;
  bool _busy = false;

  /// Day picked in the week strip; null = today.
  DateTime? day;

  /// The logger's own plan (Probid 23 Dec): [workout] = that workout's day and exercises (a running catch-up or the
  /// rest of one), [part] = a finished workout whose left exercises are logged now, [own] = the day's own planned
  /// workout even when another day's was done on it (the Start sheet from Remaining). Never cached as Train's.
  String? workout, part;
  bool own = false;
  bool get _special => workout != null || part != null || own;

  /// Days seen or fetched ahead in this visit: a strip tap shows one at once and refreshes it; [switching] = a
  /// day not loaded yet is coming (the page shows a skeleton, Probid 30 Nov).
  final Map<String, Map<String, dynamic>> _days = {};
  bool switching = false;
  static String _k(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  void _prefetch(DateTime d) {
    for (final x in [d.subtract(const Duration(days: 1)), d.add(const Duration(days: 1))]) {
      if (_days.containsKey(_k(x))) continue;
      Services.api.get<Map<String, dynamic>>('me/train/', query: {'date': _k(x)}).then((j) => _days[_k(x)] ??= j).catchError((_) => <String, dynamic>{});
    }
  }

  void pick(DateTime d) {
    final now = DateTime.now();
    if (data != null) _days[_k(data!.date)] = data!.json;
    day = DateUtils.isSameDay(d, now) ? null : d;
    final seen = _days[_k(day ?? now)];
    if (seen != null) data = TrainData(seen);
    switching = seen == null;
    notifyListeners();
    _busy = false;
    load();
  }

  @override
  void dispose() {
    _fresh.cancel();
    Services.outbox.pending.removeListener(_sent);
    _sub?.cancel();
    super.dispose();
  }

  Future<void> start() async {
    final c = await Services.cache.read(cacheKey);
    if (c is Map && data == null) {
      data = TrainData(c.cast<String, dynamic>());
      notifyListeners();
    }
    await loadNow();
  }

  bool _again = false;

  /// [load] and wait for ITS answer. A plain [load] while another is running (a Fresh ping: app back in front)
  /// returns at once with the older data still in [data]: after an app restart the logger of a running "rest of a
  /// workout" was built from today's plan and saved today's exercises into it (phone test 25 Dec).
  Future<void> loadNow() async {
    while (_busy && !isDisposed) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    await load();
    while (_busy && !isDisposed) {
      await Future<void>.delayed(const Duration(milliseconds: 40)); // a load asked for meanwhile: its answer too
    }
  }

  Future<void> load() async {
    if (isDisposed) return;
    if (_busy) {
      _again = true; // asked again while loading: once more after this one, never keep the older answer
      return;
    }
    _busy = true;
    try {
      final d = day;
      final j = await Services.api.get<Map<String, dynamic>>('me/train/', query: {
        if (d != null) 'date': DateFormat('yyyy-MM-dd').format(d),
        'workout': ?workout,
        'part': ?part,
        if (own) 'own': '1',
      });
      if (d != day) return; // another day was picked meanwhile
      if (d == null && !_special) unawaited(Services.cache.write(cacheKey, j));
      data = TrainData(j);
      _days[_k(d ?? DateTime.now())] = j;
      switching = false;
      _prefetch(d ?? DateTime.now());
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
}

num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;
num? _nn(dynamic v) => v == null ? null : (v is num ? v : num.tryParse('$v'));
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

class TrainData {
  TrainData(this.json)
      : date = DateTime.parse('${json['date']}'),
        week = json['week'] as int?,
        weeks = json['weeks'] as int?,
        program = '${json['program'] ?? ''}',
        strip = [for (final d in (json['strip'] as List? ?? const [])) TrainDay(d as Map<String, dynamic>)],
        day = (json['day'] as Map?)?.cast<String, dynamic>(),
        exercises = [for (final (i, e) in (json['exercises'] as List? ?? const []).indexed) TrainEx(e as Map<String, dynamic>, i)],
        completed = (json['completed_today'] as Map?)?.cast<String, dynamic>(),
        live = json['in_progress'] == null ? null : LiveWorkout((json['in_progress'] as Map).cast<String, dynamic>()),
        coach = (json['trainer'] as Map?)?.cast<String, dynamic>(),
        session = json['session'] == null ? null : HomeSession((json['session'] as Map).cast<String, dynamic>()),
        lastPerformed = json['last_performed'] == null ? null : DateTime.tryParse('${json['last_performed']}'),
        bodyweight = _nn(json['bodyweight_kg'])?.toDouble();

  final Map<String, dynamic> json;
  final DateTime date;
  final int? week, weeks;
  final String program;

  /// No plan yet but one is assigned for later (AK 7): "Your plan starts Mon, 21 Dec".
  ({String name, DateTime starts})? get planStarts {
    final p = (json['plan_starts'] as Map?);
    final d = p == null ? null : DateTime.tryParse('${p['start_date']}');
    return d == null ? null : (name: '${p!['name']}', starts: d);
  }
  final List<TrainDay> strip;
  final Map<String, dynamic>? day;
  final List<TrainEx> exercises;
  final Map<String, dynamic>? completed;
  final LiveWorkout? live;
  final Map<String, dynamic>? coach;
  final HomeSession? session;
  final double? bodyweight;

  /// Start sheet: "Last performed: 3 September 2025" (null = never).
  final DateTime? lastPerformed;

  bool get hasPlan => program.isNotEmpty;
  bool get rest => day == null || day!['is_rest'] == true;
  String get dayName => '${day?['name'] ?? ''}';
  int? get dayId => day?['id'] as int?;
  String get note => '${day?['note'] ?? ''}';
  int get minutes => _n(day?['minutes']).toInt();
  int get totalSets => exercises.fold(0, (a, e) => a + e.sets);
  int get exercisesDone => exercises.where((e) => e.done).length;
  bool get finished => completed != null;

  /// D-113 / D-114 (Vimal, Probid 9 Dec): another day's workout of this week (earlier or later) can be done today
  /// ("Start as today"). It counts for that day and is logged on today. Never last week; one workout a day.
  bool get canCatchUp => json['can_catch_up'] == true;

  /// D-137 (Probid 1 Jan 2027): a free day of this week before today (rest or missed) — other workouts of the week
  /// that can be logged on it (today's, a later one, another missed one). Each counts for its own day.
  List<({DateTime date, int dayId, String name, bool today})> get logHere => [
        for (final x in (json['log_here'] as List? ?? const []))
          if (x is Map)
            (date: DateTime.parse('${x['date']}'), dayId: _n(x['program_day']).toInt(), name: '${x['name'] ?? 'Workout'}', today: x['today'] == true),
      ];

  /// The week as a list (phone Train page, D-115): one row per date of this week.
  List<WeekRow> get weekRows => [
        for (final x in ((json['this_week'] as Map?)?['days'] as List? ?? const [])) WeekRow((x as Map).cast<String, dynamic>()),
      ];
  int get weekPlanned => _n((json['this_week'] as Map?)?['planned']).toInt();
  int get weekDone => _n((json['this_week'] as Map?)?['done']).toInt();
  int get weekRemaining => ((json['this_week'] as Map?)?['remaining'] as List? ?? const []).length;

  /// This day's card shows another day's workout, done on this day (D-114): "Tuesday's workout, done today".
  DateTime? get doneFor => json['done_for'] == null ? null : DateTime.tryParse('${json['done_for']}');

  /// A workout was finished today: one a day, so nothing else starts today (Probid 9 Dec).
  bool get todayDone => json['today_done'] == true;

  /// The day's finished workout still has planned exercises not logged (Probid 23 Dec): "Remaining (2)" on the
  /// card, with Log now when they can be logged today (this week, nothing running).
  ({String workout, int count, bool canLog})? get left {
    final l = json['left'] as Map?;
    return l == null ? null : (workout: '${l['workout']}', count: _n(l['count']).toInt(), canLog: l['can_log'] == true);
  }

  /// Exercises not logged in the day's finished workout (Probid 23 Dec).
  List<TrainEx> get leftExercises => [for (final e in exercises) if (e.left) e];

  /// The rest of this day's workout, logged later, each its own log: [(id, date, exercises)].
  List<({String id, DateTime date, int exercises})> get parts => [
        for (final p in (json['parts'] as List? ?? const []))
          if (p is Map) (id: '${p['id']}', date: DateTime.parse('${p['date']}'), exercises: _n(p['exercises']).toInt()),
      ];

  /// A done workout that was a catch-up: the real day it was done (null = done on its own day).
  DateTime? get doneOn {
    final c = completed;
    if (c == null || c['for_date'] == null) return null;
    final on = DateTime.tryParse('${c['date']}');
    return on == null || DateUtils.isSameDay(on, date) ? null : on;
  }

  /// This day's own workout was done on another day (Probid 9 Dec): its card stays empty with one line.
  bool get moved => doneOn != null;

  /// The day shown is today (the strip can show another day).
  bool get isToday => DateUtils.isSameDay(date, DateTime.now());
  bool get isPast => !isToday && date.isBefore(DateTime.now());
  String get coachFull => '${coach?['full_name'] ?? 'Your coach'}';
  String get coachFirst => coachFull.split(' ').first;
  String get coachInitials => '${coach?['initials'] ?? ''}';

  /// Only the workout plan's name under "Train" (Probid 10 Dec: no "week 6 of 12" there).
  String get programLine => program;

  /// "Treadmill, kettlebell, mat": what to have ready.
  String get kit {
    final out = <String>[];
    for (final e in exercises) {
      final k = e.kitName;
      if (k.isNotEmpty && !out.contains(k)) out.add(k);
    }
    if (out.isEmpty) return '';
    final s = out.join(', ');
    return s[0].toUpperCase() + s.substring(1);
  }

  /// Exercise list in blocks: cardio, core, supersets and the main lifts, in plan order.
  List<TrainBlock> get blocks {
    final out = <TrainBlock>[];
    for (final e in exercises) {
      if (e.left) continue; // not logged in the day's finished workout: its own "Remaining" list (Probid 23 Dec)
      final name = e.blockName;
      if (out.isNotEmpty && out.last.name == name) {
        out.last.items.add(e);
      } else {
        out.add(TrainBlock(name, [e]));
      }
    }
    return out;
  }
}

class TrainDay {
  TrainDay(Map<String, dynamic> j)
      : date = DateTime.parse('${j['date']}'),
        name = '${j['name'] ?? ''}',
        rest = j['is_rest'] == true,
        done = j['done'] == true,
        today = j['today'] == true,
        swappedWith = j['swapped_with'] == null ? null : DateTime.tryParse('${j['swapped_with']}');
  final DateTime date;
  final String name;
  final bool rest, done, today;

  /// This week only, the plan of this day and [swappedWith] traded places (Swap day, Q3).
  final DateTime? swappedWith;
}

class LiveWorkout {
  LiveWorkout(Map<String, dynamic> j)
      : id = '${j['id']}',
        name = '${j['name'] ?? ''}',
        startedAt = _dt(j['started_at']) ?? DateTime.now(),
        pausedAt = _dt(j['paused_at']),
        setsDone = _n(j['sets_done']).toInt(),
        setsTotal = _n(j['sets_total']).toInt(),
        forDate = j['for_date'] == null ? null : DateTime.tryParse('${j['for_date']}'),
        partOf = j['part_of'] == null ? null : '${j['part_of']}';
  final String id, name;

  /// A catch-up (another day's workout) or the rest of a finished one: the logger opens its own exercises.
  final DateTime? forDate;
  final String? partOf;

  /// Not today's own workout (a catch-up or the rest of an earlier one): today's card never says "Continue workout"
  /// for it (Probid 25 Dec).
  bool get other => forDate != null || partOf != null;
  final DateTime startedAt;
  final DateTime? pausedAt;
  final int setsDone, setsTotal;
  int get elapsed => ((pausedAt ?? DateTime.now()).difference(startedAt).inSeconds).clamp(0, 99 * 3600);
}

class TrainBlock {
  TrainBlock(this.name, this.items);
  final String name;
  final List<TrainEx> items;

  /// "1 exercise · 35 min" / "2 exercises · 6 sets, rest 45 s".
  String get sub {
    final n = items.length;
    final head = '$n ${n == 1 ? 'exercise' : 'exercises'}';
    if (items.isNotEmpty && items.first.inCircuit) {
      final r = items.first.sets;
      return '$head · $r ${r == 1 ? 'round' : 'rounds'}';
    }
    if (items.every((e) => e.kind == ExKind.cardio)) {
      final mins = items.map((e) => e.reps).where((r) => r.isNotEmpty).join(', ');
      return mins.isEmpty ? head : '$head · $mins';
    }
    final sets = items.fold(0, (a, e) => a + e.sets);
    final rests = items.map((e) => e.rest).toSet();
    return '$head · $sets sets${rests.length == 1 && rests.first > 0 ? ', rest ${restText(rests.first)}' : ''}';
  }
}

enum ExKind { weight, time, cardio }

/// One planned exercise with everything the Train list, the guide and the logger need.
class TrainEx {
  TrainEx(this.json, this.index)
      : peId = _n(json['id']).toInt(),
        full = (json['exercise_full'] as Map?)?.cast<String, dynamic>() ?? const {},
        sets = _n(json['sets']).toInt(),
        reps = '${json['reps'] ?? ''}',
        rpe = _nn(json['rpe'])?.toInt(),
        rest = _n(json['rest_seconds']).toInt(),
        tempo = '${json['tempo'] ?? ''}',
        targetKg = _nn(json['target_weight_kg'])?.toDouble(),
        note = '${json['note'] ?? ''}',
        superset = '${json['superset_group'] ?? ''}',
        circuit = (json['circuit'] as Map?)?.cast<String, dynamic>() ?? const {},
        lastTime = [for (final s in (json['last_time'] as List? ?? const [])) (s as Map).cast<String, dynamic>()],
        pr = (json['pr'] as Map?)?.cast<String, dynamic>(),
        setsDone = _n(json['sets_done']).toInt(),
        focusMetric = '${json['focus_metric'] ?? 'volume'}',
        bpmMin = _nn(json['bpm_min'])?.toInt(),
        bpmMax = _nn(json['bpm_max'])?.toInt(),
        restWarmup = _nn(json['rest_warmup_seconds'])?.toInt(),
        restDrop = _nn(json['rest_drop_seconds'])?.toInt(),
        restLocked = json['rest_locked'] == true,
        restPref = (json['rest_pref'] as Map?)?.cast<String, dynamic>(),
        setRests = {
          for (final r in (json['set_rests'] as List? ?? const []))
            if (r is Map && r['set'] is num)
              (r['set'] as num).toInt(): (rest: _nn(r['rest'])?.toInt(), extra: _nn(r['extra'])?.toInt(), label: '${r['extra_label'] ?? ''}'.trim()),
        };

  final Map<String, dynamic> json, full;
  final int index, peId, sets, rest, setsDone;
  final String reps, tempo, note, superset;
  final int? rpe, bpmMin, bpmMax;
  final double? targetKg;
  final String focusMetric;

  /// The circuit this exercise is in (tracker P): {key, name, rounds, rest_exercises, rest_rounds}; empty when none.
  /// Its sets are the rounds; the rest comes from the circuit, not from the exercise.
  final Map<String, dynamic> circuit;
  String get circuitKey => '${circuit['key'] ?? ''}';
  bool get inCircuit => circuitKey.isNotEmpty;
  String get circuitName => '${circuit['name'] ?? 'Circuit'}';
  int get restExercises => _n(circuit['rest_exercises']).toInt();
  int get restRounds => _n(circuit['rest_rounds']).toInt();

  /// Rest (tracker G44/G47): the coach's rest after a warm-up / drop set (null = [rest]), whether the coach locked it,
  /// and the client's own timers for this exercise ({work, warmup, drop}, each null = the coach's).
  final int? restWarmup, restDrop;
  final bool restLocked;
  final Map<String, dynamic>? restPref;

  /// The plan's own rest for one set (tracker M75), by set number: [rest] null = the exercise's rest for its type;
  /// [extra] = a second timer that starts when that rest ends, named [label] ("Walk").
  final Map<int, ({int? rest, int? extra, String label})> setRests;

  /// Cardio: "Target 120–140 bpm" (the coach's range, tracker F42).
  String get bpmText => bpmMin == null && bpmMax == null
      ? ''
      : bpmMin != null && bpmMax != null
          ? '$bpmMin–$bpmMax bpm'
          : bpmMin != null
              ? 'from $bpmMin bpm'
              : 'up to $bpmMax bpm';
  final List<Map<String, dynamic>> lastTime;
  final Map<String, dynamic>? pr;

  String get exId => '${full['id'] ?? json['exercise']}';
  String get name => '${full['name'] ?? ''}';
  String get muscle => '${full['muscle_group'] ?? ''}';
  String get primary => '${full['primary_muscle'] ?? ''}';
  String get equipment => '${full['equipment'] ?? ''}';
  String get level => '${full['level'] ?? ''}';
  String get logType => '${full['log_type'] ?? 'weight_reps'}';
  String get videoTitle => '${full['video_title'] ?? ''}';
  String get youtube => '${full['youtube_url'] ?? ''}';
  bool get hasVideo => full['video'] != null || youtube.isNotEmpty;

  /// The uploaded video or picture the guide shows: kind 'video' | 'image', url, title, duration. Null when none.
  Map<String, dynamic>? get media => (full['media'] as Map?)?.cast<String, dynamic>();
  String get mediaKind => '${media?['kind'] ?? ''}';
  String get mediaUrl => '${media?['url'] ?? ''}';
  int get mediaSeconds => _n(media?['duration']).toInt();

  /// Picture for the exercise tile (video cover or YouTube still); null shows the icon.
  String? get thumb => full['thumb'] is String && (full['thumb'] as String).isNotEmpty ? full['thumb'] as String : null;
  int get coverAt => _n(full['cover_at_seconds']).toInt();
  List<String> get howTo => [for (final s in (full['how_to'] as List? ?? const [])) '$s'];
  List<String> get cues => [for (final s in (full['form_cues'] as List? ?? const [])) '$s'];
  List<(String, String)> get also => [
        for (final a in (full['also_works'] as List? ?? const []))
          if (a is Map) ('${a['muscle']}', '${a['level']}' == 'strong' ? 'Strong' : 'Light'),
      ];

  ExKind get kind => logType == 'distance' || muscle == 'cardio'
      ? ExKind.cardio
      : logType == 'time'
          ? ExKind.time
          : ExKind.weight;
  bool get bodyweight => logType == 'bodyweight_reps';
  bool get done => sets > 0 && setsDone >= sets;

  /// Planned, with nothing logged in the day's finished workout (Probid 23 Dec): listed under "Remaining".
  bool get left => json['left'] == true;

  /// Logged later, in its own part of the workout: the day it was done.
  DateTime? get doneOn => json['done_on'] == null ? null : DateTime.tryParse('${json['done_on']}');

  String get blockName => inCircuit
      ? 'Circuit · $circuitName'
      : superset.isNotEmpty
      ? 'Superset $superset'
      : kind == ExKind.cardio
          ? 'Cardio'
          : muscle == 'core'
              ? 'Core'
              : 'Strength';

  /// "3 × 15 · RPE 7 · rest 60 s", "35 min".
  /// Added by the client on top of the plan (Probid 30 Nov): no coach target, tagged "Added".
  bool get isAdded => json['extra'] == true;

  /// An exercise the client added: the library exercise with no plan numbers.
  static TrainEx added(Map<String, dynamic> full, int index) => TrainEx({
        'id': 0,
        'exercise': full['id'],
        'exercise_full': full,
        'sets': 0,
        'reps': '',
        'rest_seconds': full['default_rest_seconds'] ?? 90,
        'extra': true,
      }, index);

  /// The coach's alternatives for this exercise (Q5): full exercise JSON, picked from Skip in the logger.
  List<Map<String, dynamic>> get alternatives => [for (final a in (json['alternatives_full'] as List? ?? const [])) (a as Map).cast<String, dynamic>()];

  String get target {
    if (isAdded) return 'Added by you';
    if (kind == ExKind.cardio) return [reps, if (bpmText.isNotEmpty) bpmText, if (rpe != null) 'RPE $rpe'].where((s) => s.isNotEmpty).join(' · ');
    if (inCircuit) return [reps, if (targetKg != null) U.wt(targetKg), if (rpe != null) 'RPE $rpe'].where((s) => s.isNotEmpty).join(' · ');
    return ['$sets × $reps', if (targetKg != null) U.wt(targetKg), if (rpe != null) 'RPE $rpe', if (rest > 0) 'rest ${restText(rest)}'].join(' · ');
  }

  /// What to put out for the Train header ("treadmill", "kettlebell", "mat").
  String get kitName {
    if (kind == ExKind.cardio) return name.toLowerCase().contains('treadmill') ? 'treadmill' : (name.toLowerCase().contains('bike') ? 'bike' : 'cardio machine');
    return switch (equipment) {
      'barbell' => 'barbell',
      'dumbbell' => 'dumbbells',
      'cable' => 'cable machine',
      'machine' => name.toLowerCase(),
      'kettlebell' => 'kettlebell',
      'band' => 'band',
      'bodyweight' => 'mat',
      _ => '',
    };
  }

  // ── guide sheet

  String get muscleLabel => label(muscle);
  String get equipmentLabel => label(equipment);
  String get levelLabel => label(level);
  String get logsLabel => switch (logType) {
        'bodyweight_reps' => 'Bodyweight × reps',
        'time' => 'Seconds',
        'distance' => 'Minutes + heart rate (BPM)',
        _ => '${U.w} × reps',
      };

  /// The three tiles under Today's target: sets · reps (or time) · rest.
  List<(String, String)> get tiles {
    final m = RegExp(r'^([\d.]+(?:\s?[–-]\s?[\d.]+)?(?:\s?(?:s|sec|min))?)\s*(.*)$').firstMatch(reps.trim());
    var v = reps, l = 'reps';
    if (m != null) {
      v = m.group(1)!;
      final rest = m.group(2)!.trim();
      l = rest.isNotEmpty ? rest : (RegExp(r'(s|sec|min)$').hasMatch(v) ? 'time' : 'reps');
    }
    return [('$sets', sets == 1 ? 'set' : 'sets'), (v, l), (rest > 0 ? '${rest}s' : '—', 'rest')];
  }

  /// "RPE 7 / 10 · tempo not set · 12 kg".
  String get extra => [
        if (rpe != null) 'RPE $rpe / 10',
        if (kind == ExKind.weight) tempo.isEmpty ? 'tempo not set' : 'tempo $tempo' else if (tempo.isNotEmpty) 'tempo $tempo',
        if (targetKg != null) U.wt(targetKg),
      ].join(' · ');

  /// One set from history as text: "12 × 15", "BW × 10", "30 s", "35 min · 2.8 km".
  String setText(Map<String, dynamic> s) {
    final w = _nn(s['weight_kg'])?.toDouble(), r = _nn(s['reps'])?.toInt(), sec = _nn(s['seconds'])?.toInt();
    final bw = s['bw'] == true || s['is_bodyweight'] == true;
    return switch (kind) {
      ExKind.cardio => [if (sec != null) '${sec ~/ 60} min', if (_nn(s['bpm']) != null) '${_nn(s['bpm'])} bpm'].join(' · '),
      ExKind.time => sec == null ? '—' : '$sec s',
      ExKind.weight => '${bw ? bwKg(w ?? 0) : U.wNum(w ?? 0)} × ${r ?? '—'}',
    };
  }

  String get lastText => lastTime.isEmpty ? 'not done yet' : lastTime.map(setText).join(' · ');

  /// "16 kg", "45 kg × 6", "40 s".
  String get prText {
    final p = pr;
    if (p == null) return '';
    if (p['seconds'] != null) return '${p['seconds']} s';
    return U.wt(_n(p['weight_kg']));
  }

  String get prLong {
    final p = pr;
    if (p == null) return '';
    if (p['seconds'] != null) return '${p['seconds']} s';
    return '${U.wt(_n(p['weight_kg']))}${p['reps'] != null ? ' × ${p['reps']}' : ''}';
  }

  /// Body map colour per region: p primary, s strong, l light.
  Map<String, String> get map {
    final out = <String, String>{};
    void put(String muscleName, String lv) {
      for (final r in regionsOf(muscleName)) {
        final have = out[r];
        if (have == null || 'psl'.indexOf(lv) < 'psl'.indexOf(have)) out[r] = lv;
      }
    }

    put(primary.isEmpty ? muscleLabel : primary, 'p');
    for (final (m, lv) in also) {
      put(m, lv == 'Strong' ? 's' : 'l');
    }
    return out;
  }
}

/// Muscle names in the library → body map regions.
List<String> regionsOf(String muscle) {
  final m = muscle.toLowerCase();
  if (m.contains('pector') || m.contains('chest')) return ['chest'];
  if (m.contains('shoulder') || m.contains('delt')) return ['shoulders'];
  if (m.contains('bicep')) return ['biceps'];
  if (m.contains('tricep')) return ['triceps'];
  if (m.contains('forearm') || m.contains('grip')) return ['forearms'];
  if (m.contains('oblique')) return ['obliques'];
  if (m.contains('abs') || m == 'core') return ['abs', 'obliques'];
  if (m.contains('trap') || m.contains('upper back')) return ['traps'];
  if (m.contains('lower back')) return ['lowback'];
  if (m.contains('lat') || m.contains('back')) return ['back'];
  if (m.contains('glute') || m.contains('hip')) return ['glutes'];
  if (m.contains('quad') || m == 'legs') return ['quads'];
  if (m.contains('hamstring')) return ['hamstrings'];
  if (m.contains('calf') || m.contains('calves')) return ['calves'];
  return const [];
}

// ─────────────────────────────── Past workouts (`GET me/workouts/`)

class PastRow {
  PastRow(Map<String, dynamic> j)
      : id = '${j['id']}',
        name = '${j['name'] ?? 'Workout'}',
        date = DateTime.parse('${j['date']}'),
        seconds = _n(j['duration_seconds']).toInt(),
        exercises = _n(j['exercises']).toInt(),
        sets = _n(j['sets_done']).toInt(),
        effort = _nn(j['effort'])?.toInt(),
        note = '${j['note'] ?? ''}',
        pr = j['has_pr'] == true,
        edited = _n(j['edited']).toInt(),
        part = j['part_of'] != null,
        prs = _n(j['prs']).toInt(),
        volume = _n(j['volume']).toDouble(),
        startedAt = DateTime.tryParse('${j['started_at'] ?? ''}')?.toLocal(),
        summary = [
          for (final r in (j['summary'] as List? ?? const []))
            (name: '${(r as Map)['name'] ?? ''}', sets: _n(r['sets']).toInt(), best: '${r['best'] ?? ''}'),
        ];
  final String id, name, note;

  /// History card (Strong): PR count, kg lifted, when it started, and per exercise its sets and best set.
  final int prs;
  final double volume;
  final DateTime? startedAt;
  final List<({String name, int sets, String best})> summary;
  final DateTime date;
  final int seconds, exercises, sets;

  /// Times the client edited it after finishing (H52).
  final int edited;

  /// The remaining exercises of an earlier workout, logged later as their own log (Probid 23 Dec).
  final bool part;
  final int? effort;
  final bool pr;
  int get minutes => (seconds / 60).round();
}

class PastPage {
  PastPage(Map<String, dynamic> j)
      : rows = [for (final r in (j['results'] as List? ?? const [])) PastRow(r as Map<String, dynamic>)],
        count = _n(j['count']).toInt(),
        next = j['next'] as String?,
        since = j['since'] == null ? null : DateTime.tryParse('${j['since']}');
  final List<PastRow> rows;
  final int count;
  final String? next;
  final DateTime? since;
}

Future<PastPage> loadPast({String? name, int page = 1}) async {
  final q = <String, dynamic>{'page': page, 'page_size': 25, 'name': ?name};
  final j = await Services.api.get<Map<String, dynamic>>('me/workouts/', query: q);
  return PastPage(j);
}

/// One finished workout, its sets grouped by exercise in the order done.
class PastDetail {
  PastDetail(this.j)
      : row = PastRow({...j, 'exercises': 0, 'has_pr': false}),
        groups = _group(j['sets'] as List? ?? const [], [for (final x in (j['order'] as List? ?? const [])) '$x']);
  final Map<String, dynamic> j;
  final PastRow row;

  /// Exercises skipped that day: name, reason, what was done instead (Probid 30 Nov).
  List<Map> get skipped => [for (final x in (j['skipped'] as List? ?? const [])) x as Map];
  final List<({String name, String logType, bool pr, List<Map<String, dynamic>> sets})> groups;

  static List<({String name, String logType, bool pr, List<Map<String, dynamic>> sets})> _group(List sets, [List<String> saved = const []]) {
    final order = <String>[];
    final by = <String, List<Map<String, dynamic>>>{};
    for (final s in sets) {
      final m = (s as Map).cast<String, dynamic>();
      if (m['done'] != true) continue;
      final k = '${m['exercise']}';
      if (!by.containsKey(k)) order.add(k);
      by.putIfAbsent(k, () => []).add(m);
    }
    // the order the client set in the logger wins (Probid 2 Dec); exercises not in it keep the done order, last
    if (saved.isNotEmpty) {
      int at(String k) => saved.contains(k) ? saved.indexOf(k) : saved.length + order.indexOf(k);
      order.sort((a, b) => at(a).compareTo(at(b)));
    }
    return [
      for (final k in order)
        (
          name: '${by[k]!.first['exercise_name'] ?? ''}',
          logType: '${by[k]!.first['log_type'] ?? 'weight_reps'}',
          pr: by[k]!.any((s) => s['is_pr'] == true),
          sets: by[k]!..sort((a, b) => _n(a['set_number']).compareTo(_n(b['set_number']))),
        ),
    ];
  }

  /// Text of a logged set by its exercise's log type.
  /// Body weight that day (bodyweight sets show "BW (72 kg) × 12", tracker I57).
  double? get bodyKg => _nn(j['body_kg'])?.toDouble();

  static String setText(String logType, Map<String, dynamic> s, {double? body}) {
    final w = _nn(s['weight_kg'])?.toDouble(), r = _nn(s['reps'])?.toInt(), sec = _nn(s['seconds'])?.toInt();
    final bpm = _nn(s['bpm'])?.toInt();
    if (logType == 'distance') {
      // cardio: the heart rate next to the coach's range, "112 bpm (target 120–140)"
      final t = s['bpm_target'];
      final range = t is List && t.length == 2 && t.any((v) => v != null) ? ' (target ${t.where((v) => v != null).join('–')})' : '';
      return [if (sec != null) '${(sec / 60).round()} min', if (bpm != null) '$bpm bpm$range'].join(' · ');
    }
    if (logType == 'time') return sec == null ? '—' : '$sec s';
    final bw = s['is_bodyweight'] == true;
    final b = body == null ? bwKg(w ?? 0) : 'BW (${U.wt(body)})${(w ?? 0) == 0 ? '' : ' ${(w ?? 0) > 0 ? '+' : '−'}${U.wNum((w ?? 0).abs())}'}';
    return '${bw ? b : U.wt(w ?? 0)} × ${r ?? '—'}';
  }
}

Future<PastDetail> loadPastDetail(String id) async => PastDetail(await Services.api.get<Map<String, dynamic>>('me/workouts/$id/'));

// ─────────────────────────────── Text helpers

String label(String v) => v.isEmpty ? '' : v[0].toUpperCase() + v.substring(1).replaceAll('_', ' ');

/// 12.0 → "12", 12.5 → "12.5".
String kg(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(v * 10 == (v * 10).roundToDouble() ? 1 : 2);

/// Bodyweight with added load: "BW", "BW+5", "BW−5". [add] is already in the client's unit (a logger box).
String bwText(double add) => add == 0 ? 'BW' : (add > 0 ? 'BW+${kg(add)}' : 'BW−${kg(-add)}');

/// The same from a load in kg: shown in the client's unit (D-105).
String bwKg(double addKg) => bwText(addKg == 0 ? 0 : double.parse(U.wNum(addKg)));

/// 60 → "60 s", 150 → "150 s"; whole minutes from 2 min up ("2 min").
String restText(int s) => s >= 120 && s % 60 == 0 ? '${s ~/ 60} min' : '$s s';

/// Timer text: "18:25", "1:02:09".
String clockText(int s) {
  final h = s ~/ 3600, m = (s ~/ 60) % 60, sec = s % 60;
  return h > 0 ? '$h:${'$m'.padLeft(2, '0')}:${'$sec'.padLeft(2, '0')}' : '${s ~/ 60}:${'$sec'.padLeft(2, '0')}';
}

String dayUpper(DateTime d) => DateFormat('EEE, d MMM').format(d);

/// First day whose workout can still be edited or logged afterwards (Probid 5 Dec, same rule as the server's
/// `edit_window_start`): any day of this week (Mon–Sun); on a Monday only yesterday (last Sunday) too.
DateTime editWindowStart([DateTime? now]) {
  final t = DateUtils.dateOnly(now ?? DateTime.now());
  final back = t.weekday - 1 < 1 ? 1 : t.weekday - 1;
  return t.subtract(Duration(days: back));
}

/// A past day (before today) whose workout can still be edited or logged afterwards.
bool editablePastDay(DateTime d, [DateTime? now]) {
  final day = DateUtils.dateOnly(d), t = DateUtils.dateOnly(now ?? DateTime.now());
  return !day.isBefore(editWindowStart(t)) && day.isBefore(t);
}

/// One date of this week in the phone Train list (D-115, Probid 9 Dec): what was planned, what really happened.
/// [status]: done / done_for (another day's workout done here) / moved (its workout was done on [doneOn]) / missed /
/// pushed (today's own, after another day's was done today) / today / upcoming / rest.
class WeekRow {
  WeekRow(this.json) : date = DateTime.parse('${json['date']}');
  final Map<String, dynamic> json;
  final DateTime date;
  String get status => '${json['status']}';
  String get planned => '${json['planned'] ?? ''}';
  String get doneName => '${json['done_name'] ?? ''}';
  DateTime? get doneFor => json['done_for'] == null ? null : DateTime.tryParse('${json['done_for']}');
  DateTime? get doneOn => json['done_on'] == null ? null : DateTime.tryParse('${json['done_on']}');
  int? get dayId => json['program_day'] as int?;
  int get exercises => _n(json['exercises']).toInt();
  int get sets => _n(json['sets']).toInt();
  int get minutes => (_n(json['duration_seconds']) / 60).round();
  int get setsDone => _n(json['sets_done']).toInt();
  int get setsPlanned => _n(json['sets_planned']).toInt();
  bool get canStart => json['can_start'] == true;
  bool get rest => status == 'rest';
  bool get isToday => DateUtils.isSameDay(date, DateTime.now());
}
