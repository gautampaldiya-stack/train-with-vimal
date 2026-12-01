import 'package:twv/core/safe_notifier.dart';

import '../../../app/services.dart';
import '../../../core/api/api_error.dart';
import '../../library/programs/set_rests.dart';
import 'cp_common.dart';
import 'cp_model.dart';

/// Plans tab data: the 4 slots of one client, each with current / up next / history, plus what the open slot
/// needs to draw its days (workout tree, meal plan meals, habits this week).
///
/// APIs: `clients/<id>/programs/` (+ `custom-structure/`, master `programs/<id>/`), `clients/<id>/meal-plans/`
/// (+ `<assignment>/meals/`: the client's own copy or the master), `clients/<id>/supplement-plans/`,
/// `clients/<id>/habit-plan/`, `clients/<id>/habits/`.
class PlansData extends SafeNotifier {
  PlansData(this.c);
  final CpController c;

  Map programs = const {}, meals = const {}, supps = const {}, habits = const {};
  Map? habitWeek;

  /// Workout: the tree the client follows (their copy or the master) and the master to compare with.
  Map? wTree, wMaster;

  /// Day swaps of this week (Q3): "Thu ↔ Fri" lines, shown under the day strip.
  List<String> swaps = const [];

  /// Meal plan: what the client follows (their copy, else the master): meals (each with `weekday`, null = every
  /// day), options, foods; `custom`, `own_days`.
  Map? mealPlan;
  bool loading = true;
  ApiError? error;

  String get id => c.id;

  static List<Map> rows(Map m, String k) => [for (final r in (m[k] as List?) ?? const []) r as Map];

  Map? get workout => rows(programs, 'current').firstOrNull;
  Map? get workoutNext => rows(programs, 'up_next').firstOrNull;
  Map? get meal => rows(meals, 'current').firstOrNull;
  Map? get mealNext => rows(meals, 'up_next').firstOrNull;

  Future<void> load() async {
    try {
      final r = await Future.wait([
        Services.api.get<Map>('clients/$id/programs/'),
        Services.api.get<Map>('clients/$id/meal-plans/'),
        Services.api.get<Map>('clients/$id/supplement-plans/'),
        Services.api.get<Map>('clients/$id/habit-plan/'),
        Services.api.get<Map>('clients/$id/habits/'),
      ]);
      programs = r[0];
      meals = r[1];
      supps = r[2];
      habits = r[3];
      habitWeek = r[4];
      await Future.wait([_workoutTree(), _mealPlan()]);
      error = null;
    } on ApiError catch (e) {
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _workoutTree() async {
    final w = workout;
    wTree = wMaster = null;
    if (w == null) return;
    wTree = await Services.api.get<Map>('clients/$id/programs/${w['id']}/custom-structure/');
    try {
      final r = await Services.api.get<Map>('clients/$id/swaps/');
      final days = [for (final x in (r['days'] as List? ?? const [])) x as Map];
      swaps = [
        for (final x in days)
          if (x['swap'] != null && '${x['date']}'.compareTo('${(x['swap'] as Map)['with']}') < 0) '${x['weekday']} ↔ ${(x['swap'] as Map)['with_weekday']}',
      ];
    } on ApiError {
      swaps = const [];
    }
    if (w['custom'] == true) {
      try {
        wMaster = await Services.api.get<Map>('programs/${w['program']}/');
      } on ApiError {
        wMaster = null; // master gone: no "changed" marks
      }
    }
  }

  Future<void> _mealPlan() async {
    final m = meal;
    mealPlan = m == null ? null : await Services.api.get<Map>('clients/$id/meal-plans/${m['id']}/meals/');
  }

  /// After any change: reload this tab and the header / Overview / counts.
  Future<void> reload() async {
    await load();
    c.refresh();
  }
}

// ─────────────────────────────── meal plan helpers

/// The meals of a weekday (0 = Mon): that day's own meals (a client copy), else the every-day ones.
List<Map> mealsOnDay(Map? plan, int weekday) {
  final all = [for (final m in (plan?['meals'] as List?) ?? const []) m as Map];
  final own = all.where((m) => m['weekday'] == weekday).toList();
  return own.isNotEmpty ? own : all.where((m) => m['weekday'] == null).toList();
}

/// Weekdays with their own meals in the client's copy.
Set<int> ownMealDays(Map? plan) => {for (final m in (plan?['meals'] as List?) ?? const []) if ((m as Map)['weekday'] != null) (m['weekday'] as num).toInt()};

// ─────────────────────────────── workout tree helpers

/// Week of the plan the client is on (1-based), or 1 before it starts.
int planWeek(Map a) => ((a['week'] as num?) ?? 1).toInt();

List<Map> weeksOf(Map? tree) => [for (final w in (tree?['program_weeks'] as List?) ?? const []) w as Map];

Map? weekOf(Map? tree, int n) {
  final ws = weeksOf(tree);
  return ws.where((w) => w['number'] == n).firstOrNull ?? (ws.isEmpty ? null : ws.last);
}

/// Day `weekday` (0 = Mon) of a week; null = not in the plan (a rest day).
Map? dayOf(Map? week, int weekday) => [for (final d in (week?['days'] as List?) ?? const []) d as Map].where((d) => d['weekday'] == weekday).firstOrNull;

List<Map> exercisesOf(Map? day) => [for (final e in (day?['exercises'] as List?) ?? const []) e as Map];

bool isRest(Map? day) => day == null || day['is_rest'] == true || exercisesOf(day).isEmpty;

/// A cardio exercise: the coach sets a target BPM range for it (tracker F42).
bool isCardio(Map e) {
  final x = (e['exercise_detail'] as Map?) ?? const {};
  return x['log_type'] == 'distance' || x['muscle_group'] == 'cardio';
}

String exName(Map e) => '${(e['override'] as Map?)?['name'] ?? (e['exercise_detail'] as Map?)?['name'] ?? 'Exercise'}';

String restText(Object? s) {
  final n = (s as num?)?.toInt() ?? 0;
  if (n == 0) return '';
  if (n >= 60 && n % 60 == 0) return '${n ~/ 60} min';
  if (n > 60) return '${n ~/ 60} min ${n % 60} s';
  return '$n s';
}

String loadText(Map e) {
  final kg = e['target_weight_kg'];
  if (kg == null || '$kg'.isEmpty) return '';
  return cpKg(kg);
}

// ─────────────────────────────── Circuits (tracker P, Probid 1 Dec)

/// The circuit an exercise is in: {key, name, rounds, rest_exercises, rest_rounds}; empty when it is not in one.
Map circuitOf(Map e) => (e['circuit'] as Map?) ?? const {};
String circuitKey(Map e) => '${circuitOf(e)['key'] ?? ''}';
bool inCircuit(Map e) => circuitKey(e).isNotEmpty;

/// "3 rounds · 15 s between exercises · 1 min between rounds".
String circuitLine(Map c) {
  final r = (c['rounds'] as num?)?.toInt() ?? 1;
  final ex = restText(c['rest_exercises']), rd = restText(c['rest_rounds']);
  return [
    '$r ${r == 1 ? 'round' : 'rounds'}',
    ex.isEmpty ? 'no rest between exercises' : '$ex between exercises',
    if (rd.isNotEmpty) '$rd between rounds',
  ].join(' · ');
}

/// A key no circuit of the day uses yet: C1, C2, …
String newCircuitKey(List ex) {
  final used = {for (final e in ex) circuitKey(e as Map)};
  var n = 1;
  while (used.contains('C$n')) {
    n++;
  }
  return 'C$n';
}

/// The day's circuits as (first index, last index, settings), in order. Members always sit together.
List<(int, int, Map)> circuitBlocks(List ex) {
  final out = <(int, int, Map)>[];
  for (var i = 0; i < ex.length; i++) {
    final k = circuitKey(ex[i] as Map);
    if (k.isEmpty) continue;
    var j = i;
    while (j + 1 < ex.length && circuitKey(ex[j + 1] as Map) == k) {
      j++;
    }
    out.add((i, j, circuitOf(ex[i] as Map)));
    i = j;
  }
  return out;
}

/// After a move or a delete: every circuit's exercises sit together again (at the first one's place), take the
/// first one's settings, sets = rounds, and leave supersets.
void tidyCircuits(List ex) {
  final firstAt = <String, int>{};
  for (var i = 0; i < ex.length; i++) {
    final k = circuitKey(ex[i] as Map);
    if (k.isNotEmpty) firstAt.putIfAbsent(k, () => i);
  }
  if (firstAt.isEmpty) return;
  // a circuit left with one exercise is not a circuit any more: that exercise goes back to a normal row
  for (final k in firstAt.keys) {
    final members = [for (final o in ex) if (circuitKey(o as Map) == k) o];
    if (members.length < 2) {
      for (final m in members) {
        m['circuit'] = <String, dynamic>{};
      }
    }
  }
  final out = <dynamic>[];
  final placed = <String>{};
  for (final e in ex) {
    final k = circuitKey(e as Map);
    if (k.isEmpty) {
      out.add(e);
    } else if (placed.add(k)) {
      final members = [for (final o in ex) if (circuitKey(o as Map) == k) o];
      final c = Map.of(circuitOf(members.first));
      for (final m in members) {
        m['circuit'] = c;
        m['sets'] = (c['rounds'] as num?)?.toInt() ?? 1;
        m['superset_group'] = '';
      }
      out.addAll(members);
    }
  }
  ex
    ..clear()
    ..addAll(out);
}

/// One new plan row for exercise [x] (a library exercise), with its defaults.
Map<String, dynamic> planRowOf(Map x, {Map? circuit}) => {
      'exercise': x['id'],
      'exercise_detail': x,
      'superset_group': '',
      'sets': circuit != null ? circuit['rounds'] : (x['default_sets'] ?? 3),
      'reps': '${x['default_reps'] ?? '10'}',
      'rpe': x['default_rpe'],
      'rest_seconds': x['default_rest_seconds'] ?? 90,
      'tempo': '${x['default_tempo'] ?? ''}',
      'target_weight_kg': null,
      'note': '',
      'override': <String, dynamic>{},
      'circuit': circuit ?? <String, dynamic>{},
    };

/// "A1", "A2" for supersets, "1", "2" for single exercises (`.dr-num` / `.dr-num.ss`).
List<(String, bool)> tagsOf(List<Map> ex) {
  var k = 0;
  final seen = <String, int>{};
  return [
    for (final e in ex)
      if (inCircuit(e))
        // circuits: C1·1, C1·2 … shown as "1", "2" inside the circuit card
        ('${seen.update('circuit:${circuitKey(e)}', (v) => v + 1, ifAbsent: () => 1)}', true)
      else if ('${e['superset_group'] ?? ''}'.isEmpty)
        ('${++k}', false)
      else
        ('${e['superset_group']}${seen.update('${e['superset_group']}', (v) => v + 1, ifAbsent: () => 1)}', true),
  ];
}

/// "RPE 8 · tempo 3-1-1 · rest 2 min · 50 kg".
String exMeta(Map e) => [
      if (e['rpe'] != null) 'RPE ${e['rpe']}',
      if ('${e['tempo'] ?? ''}'.isNotEmpty) 'tempo ${e['tempo']}',
      if (!inCircuit(e) && restText(e['rest_seconds']).isNotEmpty) 'rest ${restText(e['rest_seconds'])}',
      if (!inCircuit(e) && SetRest.summary(e['set_rests'], (e['sets'] as num?)?.toInt() ?? 0).isNotEmpty) SetRest.summary(e['set_rests'], (e['sets'] as num?)?.toInt() ?? 0),
      if (loadText(e).isNotEmpty) loadText(e),
      if (e['bpm_min'] != null || e['bpm_max'] != null) '${e['bpm_min'] ?? '…'}–${e['bpm_max'] ?? '…'} bpm',
    ].join(' · ');

/// About how long a day takes: each set about 45 s of work plus its rest.
int dayMinutes(Map? day) {
  var s = 0;
  for (final e in exercisesOf(day)) {
    s += ((e['sets'] as num?) ?? 0).toInt() * (45 + ((e['rest_seconds'] as num?) ?? 0).toInt());
  }
  return (s / 60).round();
}

/// What changed for the client compared with the master, per exercise ("Was: Back squat") and per day.
class WorkoutDiff {
  WorkoutDiff(this.tree, this.master);
  final Map? tree, master;

  bool get on => master != null;

  Map? _masterDay(int week, int weekday) => dayOf(weekOf(master, week), weekday);

  /// null = same as the master; otherwise a short "Was: …" line.
  String? exercise(int week, int weekday, int i, Map e) {
    if (!on) return null;
    final m = exercisesOf(_masterDay(week, weekday));
    if (i >= m.length) return 'Added for this client';
    final o = m[i];
    if (o['exercise'] != e['exercise']) return 'Was: ${exName(o)}';
    final diffs = <String>[];
    if (o['sets'] != e['sets'] || '${o['reps']}' != '${e['reps']}') diffs.add('${o['sets']} × ${o['reps']}');
    if (o['rpe'] != e['rpe']) diffs.add(o['rpe'] == null ? 'no RPE' : 'RPE ${o['rpe']}');
    if ('${o['tempo'] ?? ''}' != '${e['tempo'] ?? ''}') diffs.add('${o['tempo'] ?? ''}'.isEmpty ? 'no tempo' : 'tempo ${o['tempo']}');
    if (o['rest_seconds'] != e['rest_seconds']) diffs.add('rest ${restText(o['rest_seconds'])}');
    if ('${o['target_weight_kg'] ?? ''}' != '${e['target_weight_kg'] ?? ''}') diffs.add(loadText(o).isEmpty ? 'no load' : loadText(o));
    if ('${o['note'] ?? ''}' != '${e['note'] ?? ''}') diffs.add('another note');
    if ('${o['superset_group'] ?? ''}' != '${e['superset_group'] ?? ''}') diffs.add('${o['superset_group'] ?? ''}'.isEmpty ? 'not in a superset' : 'superset ${o['superset_group']}');
    return diffs.isEmpty ? null : 'Was: ${diffs.join(' · ')}';
  }

  bool day(int week, int weekday) {
    if (!on) return false;
    final d = dayOf(weekOf(tree, week), weekday), m = _masterDay(week, weekday);
    if (isRest(d) != isRest(m) || '${d?['name'] ?? ''}' != '${m?['name'] ?? ''}' || '${d?['rest_note'] ?? ''}' != '${m?['rest_note'] ?? ''}') return true;
    final ex = exercisesOf(d);
    if (ex.length != exercisesOf(m).length) return true;
    for (var i = 0; i < ex.length; i++) {
      if (exercise(week, weekday, i, ex[i]) != null) return true;
    }
    return false;
  }

  int daysChanged(int week) => on ? [for (var i = 0; i < 7; i++) day(week, i)].where((x) => x).length : 0;
}

const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayFull = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// End date of a workout assignment (its own, or start + weeks).
DateTime? planEnd(Map a) {
  final e = cpParse(a['end_date']);
  if (e != null) return e;
  final s = cpParse(a['start_date']);
  final w = (a['weeks'] as num?)?.toInt();
  return s == null || w == null ? null : s.add(Duration(days: w * 7 - 1));
}

/// her / his / their from the client's gender.
String pronoun(CpController c) => switch ('${c.detail['gender'] ?? ''}') { 'female' => 'her', 'male' => 'his', _ => 'their' };
String pronounSub(CpController c) => switch ('${c.detail['gender'] ?? ''}') { 'female' => 'she', 'male' => 'he', _ => 'they' };

/// Working copies for the Edit exercise drawer (tracker F43). Root cause of the old bug: the drawer's inputs wrote
/// straight into the day's live exercise maps, so the list behind changed on every key press and closing the
/// drawer could not undo it. Now each exercise the drawer shows gets a copy; [apply] (Done) writes the copies back,
/// closing any other way just drops them.
class ExerciseDrafts {
  ExerciseDrafts(this.live);
  final List live;
  final _copies = <int, Map>{};

  /// The copy of exercise [n] the drawer reads and writes.
  Map of(int n) => _copies.putIfAbsent(n, () => Map.of(live[n] as Map));

  /// The copies made so far (exercise index → copy), to check them before Done.
  Iterable<MapEntry<int, Map>> get copies => _copies.entries;

  /// The copies that differ from the live exercise (opening one and leaving it as is does not count).
  List<Map> get changed => [
        for (final MapEntry(key: n, value: d) in _copies.entries)
          if (n < live.length && d.keys.any((k) => d[k] != (live[n] as Map)[k])) d,
      ];

  /// Forget exercise [n]'s copy (after Swap replaced it).
  void drop(int n) => _copies.remove(n);

  /// Done: writes every changed copy back. Returns true when anything changed.
  bool apply() {
    var changed = false;
    for (final MapEntry(key: n, value: d) in _copies.entries) {
      if (n >= live.length) continue;
      final m = live[n] as Map;
      if (d.keys.any((k) => d[k] != m[k])) {
        for (final k in d.keys) {
          m[k] = d[k];
        }
        changed = true;
      }
    }
    _copies.clear();
    return changed;
  }
}
