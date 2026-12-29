import 'package:twv/core/safe_notifier.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/services.dart';
import '../../../app/units.dart';
import '../../../core/api/api_error.dart';
import '../../../core/live/live_notice.dart';
import '../../../core/widgets/overlays.dart' show ToastKind;
import 'train_model.dart';
import 'workout_feel.dart';

export 'workout_feel.dart';

/// Set types (Strong-style, tracker F38/F39). A drop set is its own row marked D, right after the set it drops from.
enum SetKind {
  normal('normal', ''),
  warmup('warmup', 'W'),
  drop('drop', 'D'),
  failure('failure', 'F');

  const SetKind(this.api, this.letter);
  final String api, letter;
  static SetKind of(String? v) => SetKind.values.firstWhere((k) => k.api == v, orElse: () => SetKind.normal);
}

/// One set in the logger. Values stay null until the client types or ticks them; until then the
/// row shows grey placeholders (the set above, else last time, else the target).
class WSet {
  WSet({
    this.id,
    required this.key,
    required this.exId,
    this.peId,
    required this.number,
    this.weight,
    this.reps,
    this.seconds,
    this.bpm,
    this.rpe,
    this.bw = false,
    this.kind = SetKind.normal,
    this.done = false,
    this.doneAt,
    this.at,
    this.pr = false,
    this.rest,
    this.restPlanned,
    this.restActual,
  });

  int? id;
  String key;
  String exId;
  int? peId;
  int number;
  double? weight, rpe;
  int? reps, seconds, bpm;
  bool bw, done, pr;
  SetKind kind;
  DateTime? doneAt;

  bool get wu => kind == SetKind.warmup;

  /// Workout time (seconds) when it was ticked: "Where the time went".
  int? at;

  /// Rest after this set (tracker G45/G49): [rest] = this set's own timer (null = the exercise's for its type,
  /// 0 = no rest), [restPlanned] = what the timer was set to when it ran, [restActual] = what the client rested.
  int? rest, restPlanned, restActual;

  WSet copy() => WSet(id: id, key: key, exId: exId, peId: peId, number: number, weight: weight, reps: reps, seconds: seconds, bpm: bpm, rpe: rpe, bw: bw, kind: kind, done: done, doneAt: doneAt, at: at, pr: pr, rest: rest, restPlanned: restPlanned, restActual: restActual);

  bool get touched => weight != null || reps != null || seconds != null || bpm != null;

  Map<String, dynamic> toApi() => {
        'id': ?id,
        'key': key,
        'exercise': exId,
        'program_exercise': peId,
        'set_number': number,
        'weight_kg': weight?.toStringAsFixed(2),
        'reps': reps,
        'seconds': seconds,
        'bpm': bpm,
        'rpe': rpe?.toStringAsFixed(1),
        'is_bodyweight': bw,
        'is_warmup': wu,
        'set_type': kind.api,
        'done': done,
        'done_at': doneAt?.toUtc().toIso8601String(),
        'rest_seconds': rest,
        'rest_planned': restPlanned,
        'rest_actual': restActual,
      };

  Map<String, dynamic> toLocal() => {...toApi(), 'at': at, 'pr': pr};

  static double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
  static int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

  factory WSet.from(Map<String, dynamic> j, DateTime startedAt) {
    final doneAt = j['done_at'] == null ? null : DateTime.tryParse('${j['done_at']}')?.toLocal();
    return WSet(
      id: _i(j['id']),
      key: '${j['client_key'] ?? j['key'] ?? ''}'.isEmpty ? 'id:${j['id']}' : '${j['client_key'] ?? j['key']}',
      exId: '${j['exercise']}',
      peId: _i(j['program_exercise']),
      number: _i(j['set_number']) ?? 1,
      weight: _d(j['weight_kg']),
      reps: _i(j['reps']),
      seconds: _i(j['seconds']),
      bpm: _i(j['bpm']),
      rpe: _d(j['rpe']),
      bw: j['is_bodyweight'] == true,
      kind: j['set_type'] != null ? SetKind.of('${j['set_type']}') : (j['is_warmup'] == true ? SetKind.warmup : SetKind.normal),
      done: j['done'] == true,
      doneAt: doneAt,
      at: _i(j['at']) ?? doneAt?.difference(startedAt).inSeconds.clamp(0, 99 * 3600),
      pr: j['pr'] == true || j['is_pr'] == true,
      rest: _i(j['rest_seconds']),
      restPlanned: _i(j['rest_planned']),
      restActual: _i(j['rest_actual']),
    );
  }
}

typedef Toaster = void Function(String title, {String? sub, ToastKind kind, VoidCallback? undo});

/// A form video picked in the logger. It goes to the coach only when the workout is finished (tracker F41), so the
/// client can change or remove it until then. The file's path is kept on the phone, so it survives leaving the app.
class PendingVideo {
  PendingVideo({required this.exId, required this.setKey, required this.exName, required this.setLabel, required this.path, required this.name, this.bytes});
  final String exId, setKey, exName, setLabel, path, name;
  Uint8List? bytes; // web: the picked file lives only in memory

  Map<String, dynamic> toJson() => {'ex': exId, 'set': setKey, 'exName': exName, 'label': setLabel, 'path': path, 'name': name};
  static PendingVideo? from(dynamic j) => j is Map
      ? PendingVideo(exId: '${j['ex']}', setKey: '${j['set']}', exName: '${j['exName']}', setLabel: '${j['label']}', path: '${j['path']}', name: '${j['name']}')
      : null;
}

/// Focus metric beside an exercise's ⋯ (tracker F40), kept per exercise for this client.
enum FocusMetric {
  volume('volume', 'Total Volume'),
  volumeUp('volume_increase', 'Volume Increase'),
  reps('reps', 'Total Reps'),
  weightReps('weight_reps', 'Weight/Reps');

  const FocusMetric(this.api, this.label);
  final String api, label;
  static FocusMetric of(String? v) => FocusMetric.values.firstWhere((f) => f.api == v, orElse: () => FocusMetric.volume);
}

/// The running workout: timer, every exercise's sets, rest, finish. One lives for the whole workout
/// ([WorkoutController.current]), so collapsing the logger to the mini bar, going to another tab or turning the
/// phone off does not stop it (tracker F33/F34). Every change is saved on the phone at once and sent through the
/// outbox (`PUT me/workouts/<id>/state/`), so it works offline; a workout started offline is sent when finished.
class WorkoutController extends SafeNotifier {
  WorkoutController(this.plan);

  static const _cacheKey = 'workout:live';
  static const _videoKey = 'workout:videos';

  /// The workout running now (null when none). The logger, the mini bar and the notification all use it.
  static final live = ValueNotifier<WorkoutController?>(null);

  /// Goes up when a workout is finished or its effort / note is sent: Train reloads its card.
  static final saved = ValueNotifier<int>(0);
  static WorkoutController? get current => live.value;

  /// Where ⌄ (collapse) goes back to: the tab the logger was opened from.
  static String backTo = '/train';

  final TrainData plan;
  List<TrainEx> get ex => plan.exercises;
  Toaster? toast;

  String? id;
  bool local = false;

  /// Sets whose form video already went to the coach ("exercise id:set number").
  final filmed = <String>{};
  bool isFilmed(WSet s) => filmed.contains('${s.exId}:${s.number}') || videos.any((v) => v.setKey == s.key);

  /// Videos waiting for Finish.
  final videos = <PendingVideo>[];
  PendingVideo? videoOf(WSet s) {
    for (final v in videos) {
      if (v.setKey == s.key) return v;
    }
    return null;
  }

  String name = '';
  DateTime date = DateTime.now();

  /// D-113 (Vimal 9 Dec): a catch-up = the planned workout of an earlier day of this week, done today. It counts for
  /// [forDate]; [date] stays the real day it was done.
  DateTime? forDate;

  /// The rest of an earlier workout, done later (Probid 23 Dec): that workout's id. It never counts as a workout of
  /// its own, so the finish page says "remaining exercises done", not "your 13th workout" (Probid 25 Dec).
  String? partOf;
  DateTime startedAt = DateTime.now();
  DateTime? pausedAt;
  List<List<WSet>> sets = [];
  bool ready = false;
  String? failed;

  /// Focus metric per exercise index.
  late final List<FocusMetric> focus = [for (final x in ex) FocusMetric.of(x.focusMetric)];

  /// Rest timers per exercise index (tracker G44): working, warm-up and drop sets, in seconds (0 = off). The coach's
  /// plan, with the client's own timers on top unless the coach locked them.
  late final List<({int work, int warmup, int drop})> rests = [for (final x in ex) planRest(x)];

  static ({int work, int warmup, int drop}) planRest(TrainEx x) {
    final p = x.restLocked ? null : x.restPref;
    int? v(String k) => (p?[k] as num?)?.toInt();
    return (work: v('work') ?? x.rest, warmup: v('warmup') ?? x.restWarmup ?? x.rest, drop: v('drop') ?? x.restDrop ?? x.rest);
  }

  /// The rest that follows set [k] of exercise [i]: its own timer, else the exercise's for its set type.
  int restFor(int i, int k, {bool own = true}) {
    final s = sets[i][k];
    if (own && s.rest != null) return s.rest!;
    // a circuit (tracker P): the rest between exercises, or between rounds once the round is all ticked
    // (before anything is ticked the circuit's last exercise shows the rest between rounds)
    if (ex[i].inCircuit) {
      if (own && s.done && s.restPlanned != null) return s.restPlanned!; // a ticked set keeps the rest it had
      return roundDone(i, k) || (!s.done && members(i).last == i) ? ex[i].restRounds : ex[i].restExercises;
    }
    final p = planSet(i, k)?.rest;
    if (p != null) return p; // the coach gave this set its own rest (M75)
    final r = rests[i];
    return switch (s.kind) { SetKind.warmup => r.warmup, SetKind.drop => r.drop, _ => r.work };
  }

  /// The plan's own rest / extra timer for set [k] of exercise [i] (M75); null for added sets.
  ({int? rest, int? extra, String label})? planSet(int i, int k) {
    final s = sets[i][k];
    return s.peId == null ? null : ex[i].setRests[s.number];
  }

  /// The coach's extra timer after set [k] (seconds, 0 = none) and its name; none when the client turned this
  /// set's rest Off.
  ({int secs, String label}) extraFor(int i, int k) {
    final p = planSet(i, k);
    if (ex[i].inCircuit || p == null || (p.extra ?? 0) <= 0 || sets[i][k].rest == 0) return (secs: 0, label: '');
    return (secs: p.extra!, label: p.label.isEmpty ? 'Extra timer' : p.label);
  }

  /// Exercise ⋯ → Rest timers: used from now on in this workout and saved as this exercise's rest for next time.
  void setRests(int i, {required int work, required int warmup, required int drop}) {
    final x = ex[i];
    if (x.restLocked) return;
    rests[i] = (work: work, warmup: warmup, drop: drop);
    toast?.call('Rest timers saved', sub: '${x.name} · this workout and next time', kind: ToastKind.ok);
    changed();
    Services.outbox
        .enqueue('PUT', 'me/exercise-prefs/${x.exId}/', {'rest_work': work, 'rest_warmup': warmup, 'rest_drop': drop}, tag: 'exercise:pref')
        .catchError((_) => null);
  }

  /// Set menu → Rest timer for this set (G45): [v] seconds after this set only; null = the exercise's again.
  void setSetRest(int i, int k, int? v) {
    if (ex[i].restLocked) return;
    if (v == 0 && sets[i][k].rest != 0) WorkoutFeel.restSkipped(); // rest removed: same sound as a skip
    sets[i][k].rest = v;
    changed();
  }

  /// The rest running now, for the web Home Rest timer card (D-87): when it ends, what is next and the workout's
  /// route. Null when no rest runs (or it is paused).
  static final liveRest = ValueNotifier<({DateTime ends, String next, String route})?>(null);

  @override
  void notifyListeners() {
    final on = rest > 0 && !restPaused && !finished && id != null;
    final v = liveRest.value;
    if (!on) {
      if (v != null) liveRest.value = null;
    } else {
      final ends = DateTime.now().add(Duration(seconds: rest));
      if (v == null || (v.ends.difference(ends).inSeconds).abs() > 2) liveRest.value = (ends: ends, next: nextUp, route: '/train/workout');
    }
    _notice();
    super.notifyListeners();
  }

  // rest timer: seconds left (worked out from [_restEnds] while it runs, so it survives the app sleeping)
  int rest = 0, restMax = 0, restUsed = 0;
  bool restPaused = false, restOpen = false;
  (int, int) restAt = (0, -1);
  DateTime? _restEnds;

  /// Workout time when this rest began, for the set's actual rest (G49).
  int _restFrom = 0;

  /// The coach's extra timer waiting after the running rest (M75): seconds and its name. [restLabel] is the name
  /// of the extra timer while it runs (null = a normal rest).
  int _extraNext = 0;
  String _extraName = '';
  String? restLabel;

  // hold countdown on a timed set: (exercise, set, seconds left)
  (int, int, int)? hold;

  /// Workout time of the last tick or "Keep going" (for "Still working out?").
  int lastActive = 0;

  // after Finish
  bool finished = false, sent = false, _syncLater = false;
  int finalSeconds = 0, effort = 0;
  String note = '';

  /// "That's workout 12!" on the finish page (null until known).
  int? workoutNumber;

  Timer? _tick, _save;
  bool _gone = false;

  /// Opened with "Log more sets": the added sets are timed from 0:00 and added to the first total.
  bool reopened = false;

  /// Time of the earlier part(s) of a reopened workout (for "16 min = 12 + 4").
  int earlierSeconds = 0;

  int get elapsed => ((pausedAt ?? DateTime.now()).difference(startedAt).inSeconds).clamp(0, 99 * 3600);
  bool get paused => pausedAt != null;
  int get setsDone => sets.fold(0, (a, xs) => a + xs.where((s) => s.done && !s.wu).length);
  int get setsAll => sets.fold(0, (a, xs) => a + xs.where((s) => !s.wu).length);
  bool exDone(int i) => sets[i].isNotEmpty && sets[i].every((s) => s.done);
  bool get idle => ready && !finished && !paused && elapsed - lastActive >= 1800;

  /// The exercise being worked on: the first one with a set not ticked (else the last).
  int get cur {
    final i = sets.indexWhere((xs) => xs.any((s) => !s.done));
    return i < 0 ? math.max(0, ex.length - 1) : i;
  }

  TrainEx get e => ex[cur];

  // ─────────────────────────────── Circuits (tracker P)

  /// The exercises of [i]'s circuit in order (skipped ones left out); just [i] when it is not in a circuit.
  List<int> members(int i) {
    final key = ex[i].circuitKey;
    if (key.isEmpty) return [i];
    return [for (var j = 0; j < ex.length; j++) if (ex[j].circuitKey == key && !isSkipped(j)) j];
  }

  /// The circuit's rounds so far: the most sets any of its exercises has.
  int rounds(int i) => members(i).fold(0, (a, m) => math.max(a, sets[m].length));

  /// Round [k] (0-based) is done when every exercise of the circuit has its set [k] ticked.
  bool roundDone(int i, int k) {
    final ms = members(i);
    return ms.isNotEmpty && ms.every((m) => k < sets[m].length && sets[m][k].done);
  }

  /// The time of round [k] (seconds, from the end of the round before, or the last tick before the circuit, to its
  /// last tick); null until the round is done. Shown under the round header in the logger.
  int? roundSeconds(int i, int k) {
    if (!roundDone(i, k)) return null;
    final ms = members(i);
    int endOf(int r) => ms.fold(0, (a, m) => math.max(a, sets[m][r].at ?? 0));
    final end = endOf(k);
    if (k > 0 && roundDone(i, k - 1)) return math.max(0, end - endOf(k - 1));
    final firstAt = ms.fold<int>(end, (a, m) => math.min(a, sets[m][k].at ?? end));
    var start = 0;
    for (var j = 0; j < ex.length; j++) {
      if (ms.contains(j)) continue;
      for (final s in sets[j]) {
        if (s.done && s.at != null && s.at! <= firstAt && s.at! > start) start = s.at!;
      }
    }
    return math.max(0, end - start);
  }

  /// The circuit round going on now, for the line under the workout clock: its circuit's name, the round (1-based)
  /// and its time so far. Null when the next set is not in a circuit or the circuit has no tick yet.
  ({String name, int round, int secs})? get roundNow {
    final at = _nextAt;
    if (at == null || !ex[at.$1].inCircuit) return null;
    final (i, k) = at;
    final ms = members(i);
    if (!ms.any((m) => sets[m].any((s) => s.done))) return null;
    int endOf(int r) => ms.fold(0, (a, m) => r < sets[m].length ? math.max(a, sets[m][r].at ?? 0) : a);
    final int start;
    if (k > 0) {
      start = endOf(k - 1);
    } else {
      final firstAt = ms.fold<int>(elapsed, (a, m) => sets[m].isNotEmpty && sets[m][0].at != null ? math.min(a, sets[m][0].at!) : a);
      var st = 0;
      for (var j = 0; j < ex.length; j++) {
        if (ms.contains(j)) continue;
        for (final s in sets[j]) {
          if (s.done && s.at != null && s.at! <= firstAt && s.at! > st) st = s.at!;
        }
      }
      start = st;
    }
    return (name: ex[i].circuitName, round: k + 1, secs: math.max(0, elapsed - start));
  }

  /// "+ Add round": one more set for every exercise of the circuit.
  void addRound(int i) {
    for (final m in members(i)) {
      final x = ex[m], xs = sets[m];
      final last = xs.isEmpty ? null : xs.last;
      xs.add(WSet(key: const Uuid().v4(), exId: x.exId, peId: x.peId, number: (last?.number ?? 0) + 1, bw: last?.bw ?? x.bodyweight));
      _renumber(m);
    }
    changed();
  }

  /// The set to do next: the first exercise with a set left; in a circuit, round by round in the circuit's order.
  (int, int)? get _nextAt {
    var i = sets.indexWhere((xs) => xs.any((s) => !s.done));
    if (i < 0) return null;
    // the circuit going on (the last tick is in it and it has sets left) comes first, even when an exercise
    // before it is still open
    var lastI = -1, lastAt = -1;
    for (var j = 0; j < ex.length; j++) {
      for (final s in sets[j]) {
        if (s.done && (s.at ?? -1) >= lastAt) (lastI, lastAt) = (j, s.at ?? -1);
      }
    }
    if (lastI >= 0 && ex[lastI].inCircuit && members(lastI).any((m) => sets[m].any((s) => !s.done))) i = members(lastI).first;
    if (ex[i].inCircuit) {
      final ms = members(i);
      for (var k = 0; k < rounds(i); k++) {
        for (final m in ms) {
          if (k < sets[m].length && !sets[m][k].done) return (m, k);
        }
      }
    }
    return (i, sets[i].indexWhere((s) => !s.done));
  }

  /// The logger screen closed: the workout keeps running; only a finished or discarded one is let go.
  void detach() {
    toast = null;
    if (finished || failed != null) release();
  }

  /// Ends this controller (after Finish, Discard, sign out).
  void release() {
    if (!_gone) dispose();
  }

  @override
  void dispose() {
    _gone = true;
    _tick?.cancel();
    if (_save?.isActive ?? false) {
      _save!.cancel();
      _push();
    }
    if (_syncLater) _sendLocal();
    // dispose can run while the page unmounts (tree locked): the shared notifiers change on the next turn, never
    // during the build (debug assertion "setState() called when widget tree was locked", PC test 23 Dec)
    Timer.run(() {
      if (live.value == this) live.value = null;
      if (live.value == null) liveRest.value = null;
    });
    LiveNotice.clear();
    super.dispose();
  }

  // ─────────────────────────────── Open / start

  static bool _hooked = false;

  static void _hook() {
    if (_hooked) return;
    _hooked = true;
    LiveNotice.onAction = (a) => current?._action(a);
    Services.session.onSignOut.add(() async {
      final c = current;
      if (c != null) {
        c._syncLater = false;
        c.release();
      }
      await LiveNotice.clear();
    });
  }

  /// App opened (or a client signed in) while a workout was running on this phone: bring it back, so the mini bar,
  /// the clock and the notification are there without opening Train first.
  static Future<void> revive() async {
    _hook();
    if (current != null) return;
    final snap = await Services.cache.read(_cacheKey);
    if (snap is Map && snap['finished'] == true) return;
    final t = TrainController();
    try {
      await t.start();
      var d = t.data;
      // a running catch-up or the rest of a workout: its own exercises, not today's plan (as WorkoutScreen._boot)
      final lv = d?.live;
      if (lv != null && (lv.forDate != null || lv.partOf != null)) {
        t.workout = lv.id;
        await t.loadNow();
        d = t.data;
      }
      if (d == null || current != null) return;
      // No workout on this phone and none on the server: nothing to bring back. (A workout started on another
      // device comes back from the server even without the phone's copy.)
      if (d.live == null && !(snap is Map && snap['local'] == true)) {
        if (snap != null) await Services.cache.write(_cacheKey, null); // finished or discarded on another device
        return;
      }
      final c = WorkoutController(d);
      await c.open();
      if (!c.ready) c.release();
    } finally {
      t.dispose();
    }
  }

  /// [start] = program day to start; [reopen] = finished workout to log more sets on.
  Future<void> open({int? start, String? reopen, String? review, DateTime? forDate, String? part}) async {
    _hook();
    this.forDate = forDate;
    if (review != null) return _openReview(review);
    await LiveNotice.init();
    await WorkoutFeel.load();
    unawaited(WorkoutFeel.warm()); // the sounds are ready before the first tick
    try {
      final snap = await Services.cache.read(_cacheKey);
      final lv = plan.live;
      if (reopen != null) {
        final j = await Services.api.post<Map<String, dynamic>>('me/workouts/$reopen/reopen/');
        _fromServer(j);
      } else if (lv != null) {
        final mine = snap is Map && '${snap['id']}' == lv.id;
        if (mine && Services.outbox.pending.value > 0) {
          _fromLocal(snap.cast<String, dynamic>()); // changes still on their way to the server
        } else {
          try {
            _fromServer(await Services.api.get<Map<String, dynamic>>('me/workouts/${lv.id}/'));
            if (mine) restUsed = snap['rest_used'] as int? ?? restUsed; // rest is only counted on the phone
          } on ApiError catch (e) {
            if (!e.offline || !mine) rethrow;
            _fromLocal(snap.cast<String, dynamic>());
          }
        }
      } else if (snap is Map && snap['local'] == true && snap['finished'] != true) {
        _fromLocal(snap.cast<String, dynamic>()); // started offline earlier
      } else if (part != null) {
        // the rest of a finished workout (Probid 23 Dec): needs the server, it knows what is left
        _fromServer(await Services.api.post<Map<String, dynamic>>('me/workouts/', {'part_of': part}));
      } else if (start != null || plan.dayId != null) {
        await _start(start ?? plan.dayId!);
      } else {
        failed = 'There is no workout planned today.';
      }
    } on ApiError catch (e) {
      failed = e.offline ? 'You are offline. Connect to open this workout.' : e.message;
    }
    ready = failed == null;
    // A workout paused from the Train banner goes on when the logger opens.
    final resume = ready && paused && !finished;
    if (resume) {
      startedAt = startedAt.add(DateTime.now().difference(pausedAt!));
      pausedAt = null;
    }
    if (ready && reopen == null) {
      final snap = await Services.cache.read(_cacheKey);
      if (snap is Map && ('${snap['id']}' == '$id' || (local && snap['local'] == true))) _restoreRest(snap);
    }
    if (ready) {
      await _loadVideos();
      lastActive = math.max(lastActive, _lastTick() ?? 0);
      if (lastActive == 0) lastActive = elapsed;
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _second());
      _store();
      if (resume) _push();
      final old = live.value;
      if (old != null && old != this) old.release();
      live.value = this;
    }
    notifyListeners();
  }

  /// A finished workout's Congratulations page, to rate it / write to the coach later (Probid 17 Nov). Nothing
  /// runs: no clock, no notification, not the live workout.
  Future<void> _openReview(String wid) async {
    try {
      final j = await Services.api.get<Map<String, dynamic>>('me/workouts/$wid/');
      _fromServer(j);
      reopened = false;
      earlierSeconds = 0;
      finished = true;
      finalSeconds = (j['duration_seconds'] as num? ?? 0).toInt();
      final tb = j['time_breakdown'];
      restUsed = tb is Map ? (tb['rest'] as num? ?? 0).toInt() : 0;
      effort = (j['effort'] as num?)?.toInt() ?? 0;
      note = '${j['note'] ?? ''}';
      sent = j['effort'] != null;
      ready = true;
      unawaited(_count());
    } on ApiError catch (e) {
      failed = e.offline ? 'You are offline. Connect to open this workout.' : e.message;
    }
    notifyListeners();
  }

  /// Train banner ⋯ → Pause / Resume timer, without opening the logger.
  static Future<void> setPaused(String id, {required bool pause}) async {
    final c = current;
    if (c != null && c.id == id) {
      if (c.paused != pause) c.pauseToggle();
      return;
    }
    final now = DateTime.now().toUtc();
    final snap = await Services.cache.read(_cacheKey);
    if (snap is Map && '${snap['id']}' == id) {
      final m = Map<String, dynamic>.from(snap);
      final p = DateTime.tryParse('${m['paused_at']}'), st = DateTime.tryParse('${m['started_at']}');
      if (pause && p == null) m['paused_at'] = now.toIso8601String();
      if (!pause && p != null) {
        if (st != null) m['started_at'] = st.add(now.difference(p)).toUtc().toIso8601String();
        m['paused_at'] = null;
      }
      await Services.cache.write(_cacheKey, m);
    }
    try {
      await Services.outbox.enqueue('POST', 'me/workouts/$id/${pause ? 'pause' : 'resume'}/', pause ? {'at': now.toIso8601String()} : {}, tag: 'workout:pause');
    } on ApiError catch (_) {}
  }

  /// Train banner ⋯ → Discard workout.
  static Future<void> discardLive(String id) async {
    final c = current;
    if (c != null && c.id == id) {
      await c.discard();
      return;
    }
    try {
      await Services.outbox.enqueue('POST', 'me/workouts/$id/discard/', {}, tag: 'workout:discard');
    } on ApiError catch (_) {}
    await drain();
    await Services.cache.write(_cacheKey, null);
    await Services.cache.write(_videoKey, null);
    await LiveNotice.clear();
  }

  /// A workout is running on this phone (started, not finished or discarded): the exit sheet says so in bold.
  static Future<bool> hasLive() async {
    if (current != null && !current!.finished) return true;
    final snap = await Services.cache.read(_cacheKey);
    return snap is Map && snap['finished'] != true;
  }

  Future<void> _start(int dayId) async {
    try {
      final j = await Services.api.post<Map<String, dynamic>>('me/workouts/', {
        'program_day': dayId,
        if (forDate != null) 'for_date': DateFormat('yyyy-MM-dd').format(forDate!),
      });
      _fromServer(j);
    } on ApiError catch (e) {
      if (!e.offline) rethrow;
      // Offline: the whole workout lives on the phone and is sent when it is finished.
      local = true;
      id = null;
      name = plan.dayName;
      date = forDate != null ? DateTime.now() : plan.date; // a catch-up is logged on the day it is done
      startedAt = DateTime.now();
      sets = [for (final x in ex) [for (var n = 1; n <= x.sets; n++) _fresh(x, n)]];
    }
  }

  WSet _fresh(TrainEx x, int n) => WSet(key: const Uuid().v4(), exId: x.exId, peId: x.isAdded ? null : x.peId, number: n, bw: x.bodyweight);

  // ─────────────────────────────── Added and skipped exercises (Probid 30 Nov)

  /// Skipped exercises by exercise id: {exercise, program_exercise, reason, replaced_by}. Sent with the workout.
  final skipped = <String, Map<String, dynamic>>{};
  bool isSkipped(int i) => skipped.containsKey(ex[i].exId);

  /// Puts an added exercise at [at] (default: the end). Returns its index, or -1 when it is already there.
  int _addEx(Map<String, dynamic> full, {int? at}) {
    if (ex.any((x) => x.exId == '${full['id']}')) return -1;
    focus.length; // make sure the per-exercise lists exist before the list grows
    rests.length;
    final i = (at ?? ex.length).clamp(0, ex.length);
    final x = TrainEx.added(full, i);
    ex.insert(i, x);
    focus.insert(i, FocusMetric.of(x.focusMetric));
    rests.insert(i, planRest(x));
    if (sets.length < ex.length) sets.insert(math.min(i, sets.length), <WSet>[]);
    if (restAt.$1 >= i && restAt.$2 >= 0) restAt = (restAt.$1 + 1, restAt.$2);
    return i;
  }

  /// "Add exercises" under the last exercise: each comes with one empty set, ready to log.
  void addExercises(List<Map<String, dynamic>> fulls, {int? at}) {
    var pos = at;
    for (final f in fulls) {
      final i = _addEx(f, at: pos);
      if (i >= 0) {
        sets[i].add(_fresh(ex[i], 1));
        if (pos != null) pos = i + 1;
      }
    }
    changed();
  }

  /// An exercise the client added goes again (coach's exercises can only be skipped or replaced).
  void removeAdded(int i) {
    final x = ex[i];
    if (!x.isAdded) return;
    if (restAt.$1 == i && rest > 0) restSkip();
    ex.removeAt(i);
    focus.removeAt(i);
    rests.removeAt(i);
    sets.removeAt(i);
    if (restAt.$1 > i) restAt = (restAt.$1 - 1, restAt.$2);
    for (final k in skipped.keys.toList()) {
      if (skipped[k]!['replaced_by'] == x.exId) skipped[k]!['replaced_by'] = null;
    }
    changed();
  }

  /// The exercise done instead of skipped [i] (null when just skipped).
  int replacementOf(int i) {
    final id = skipped[ex[i].exId]?['replaced_by'];
    return id == null ? -1 : ex.indexWhere((x) => x.exId == '$id');
  }

  /// Skip exercise [i] with a reason; its sets not done yet go. [replace] adds the exercise done instead.
  void skip(int i, String reason, Map<String, dynamic>? replace) {
    final x = ex[i];
    skipped[x.exId] = {
      'exercise': x.exId,
      'program_exercise': x.isAdded ? null : x.peId,
      'reason': reason,
      'replaced_by': replace?['id'],
    };
    sets[i].removeWhere((s) => !s.done);
    if (replace != null) addExercises([replace], at: i + 1); // right under the skipped one
    changed();
  }

  /// Undo a skip: the planned sets come back empty. [dropReplacement]: the exercise done instead goes too.
  void unskip(int i, {bool dropReplacement = false}) {
    final r = replacementOf(i);
    final id = ex[i].exId;
    if (dropReplacement && r >= 0) {
      removeAdded(r);
      if (r < i) i--;
    }
    skipped.remove(id);
    for (var n = sets[i].length + 1; n <= math.max(1, ex[i].sets); n++) {
      sets[i].add(_fresh(ex[i], n));
    }
    changed();
  }

  /// The logger's groups (Probid 2 Dec), like Train's blocks: runs of exercises with the same block name (Cardio,
  /// Core, Superset A, Circuit · Finisher, Strength), in the order on screen.
  List<({String name, List<int> idx})> get blocks {
    final out = <({String name, List<int> idx})>[];
    for (var i = 0; i < ex.length; i++) {
      final n = ex[i].blockName;
      if (out.isNotEmpty && out.last.name == n) {
        out.last.idx.add(i);
      } else {
        out.add((name: n, idx: [i]));
      }
    }
    return out;
  }

  /// Logger → Reorder (Probid 2 Dec): the exercises in [ids] order. Their sets, rest timers and focus move with
  /// them; a running rest or hold stays on its set. The order is saved with the workout.
  void reorderTo(List<String> ids) {
    final setsBy = {for (var i = 0; i < ex.length && i < sets.length; i++) ex[i].exId: sets[i]};
    final restId = restAt.$1 >= 0 && restAt.$1 < ex.length ? ex[restAt.$1].exId : null;
    final h = hold;
    final holdId = h == null ? null : ex[h.$1].exId;
    _reorder(ids);
    sets = [for (final x in ex) setsBy[x.exId] ?? <WSet>[]];
    if (restId != null) restAt = (ex.indexWhere((x) => x.exId == restId), restAt.$2);
    if (h != null) hold = (ex.indexWhere((x) => x.exId == holdId), h.$2, h.$3);
    changed();
  }

  /// Puts the exercises in [ids] order (others keep theirs, after them). Sets are not built yet when this runs.
  void _reorder(List<String> ids) {
    focus.length;
    rests.length;
    int rank(int i) {
      final r = ids.indexOf(ex[i].exId);
      return r < 0 ? ids.length + i : r;
    }

    final order = [for (var i = 0; i < ex.length; i++) i]..sort((a, b) => rank(a).compareTo(rank(b)));
    final e = [for (final i in order) ex[i]], f = [for (final i in order) focus[i]], r = [for (final i in order) rests[i]];
    ex
      ..clear()
      ..addAll(e);
    focus
      ..clear()
      ..addAll(f);
    rests
      ..clear()
      ..addAll(r);
  }

  /// After a reload: each replacement sits right under the exercise it replaced.
  void _placeReplacements() {
    final ids = [for (final x in ex) x.exId];
    for (final r in skipped.values) {
      final by = r['replaced_by'];
      if (by == null || !ids.contains('$by') || !ids.contains('${r['exercise']}')) continue;
      ids.remove('$by');
      ids.insert(ids.indexOf('${r['exercise']}') + 1, '$by');
    }
    _reorder(ids);
  }

  void _readSkips(Object? raw) {
    skipped.clear();
    for (final r in (raw as List? ?? const [])) {
      if (r is Map) skipped['${r['exercise']}'] = {for (final k in ['exercise', 'program_exercise', 'reason', 'replaced_by']) k: r[k]};
    }
  }

  void _fromServer(Map<String, dynamic> j) {
    id = '${j['id']}';
    local = false;
    name = '${j['name'] ?? plan.dayName}';
    date = DateTime.tryParse('${j['date']}') ?? plan.date;
    forDate = j['for_date'] == null ? null : DateTime.tryParse('${j['for_date']}');
    partOf = switch (j['part_of']) { Map p => '${p['id']}', String p when p.isNotEmpty => p, _ => null };
    startedAt = DateTime.tryParse('${j['started_at']}')?.toLocal() ?? DateTime.now();
    pausedAt = j['paused_at'] == null ? null : DateTime.tryParse('${j['paused_at']}')?.toLocal();
    reopened = j['reopened_at'] != null;
    earlierSeconds = reopened ? (j['duration_seconds'] as num? ?? 0).toInt() : 0;
    restUsed = 0;
    for (final v in (j['form_videos'] as List? ?? const [])) {
      if (v is Map) filmed.add('${v['exercise']}:${v['set_number']}');
    }
    final all = [for (final s in (j['sets'] as List? ?? const [])) WSet.from((s as Map).cast<String, dynamic>(), startedAt)];
    for (final f in (j['extra_exercises'] as List? ?? const [])) {
      _addEx((f as Map).cast<String, dynamic>());
    }
    _readSkips(j['skipped']);
    _placeReplacements();
    // the order the client set (Reorder), saved with the workout: the same on another phone
    if ((j['order'] as List?)?.isNotEmpty == true) _reorder([for (final x in j['order'] as List) '$x']);
    sets = [for (final _ in ex) <WSet>[]];
    for (final s in all) {
      var i = ex.indexWhere((x) => x.peId == s.peId);
      if (i < 0) i = ex.indexWhere((x) => x.exId == s.exId);
      if (i >= 0) sets[i].add(s);
    }
    for (final (i, xs) in sets.indexed) {
      xs.sort((a, b) => a.number.compareTo(b.number));
      // planned sets that were skipped (dropped at finish) come back empty, ready to log
      for (var n = xs.length + 1; n <= ex[i].sets && !isSkipped(i); n++) {
        xs.add(_fresh(ex[i], n));
      }
    }
  }

  void _fromLocal(Map<String, dynamic> j) {
    id = j['id'] == null ? null : '${j['id']}';
    local = j['local'] == true;
    name = '${j['name'] ?? plan.dayName}';
    date = DateTime.tryParse('${j['date']}') ?? plan.date;
    forDate = j['for_date'] == null ? null : DateTime.tryParse('${j['for_date']}');
    partOf = switch (j['part_of']) { Map p => '${p['id']}', String p when p.isNotEmpty => p, _ => null };
    startedAt = DateTime.tryParse('${j['started_at']}')?.toLocal() ?? DateTime.now();
    pausedAt = j['paused_at'] == null ? null : DateTime.tryParse('${j['paused_at']}')?.toLocal();
    final raw = (j['sets'] as List? ?? const []);
    for (final f in (j['extras'] as List? ?? const [])) {
      _addEx((f as Map).cast<String, dynamic>());
    }
    _readSkips(j['skipped']);
    if (j['order'] is List) _reorder([for (final x in j['order'] as List) '$x']);
    sets = [
      for (var i = 0; i < ex.length; i++) [for (final s in (i < raw.length ? raw[i] as List : const [])) WSet.from((s as Map).cast<String, dynamic>(), startedAt)],
    ];
    restUsed = j['rest_used'] as int? ?? 0;
    reopened = j['reopened'] == true;
    earlierSeconds = j['earlier'] as int? ?? 0;
  }

  int? _lastTick() {
    int? m;
    for (final xs in sets) {
      for (final s in xs) {
        if (s.done && s.at != null) m = math.max(m ?? 0, s.at!);
      }
    }
    return m;
  }

  // ─────────────────────────────── Saving

  void changed({bool save = true}) {
    notifyListeners();
    if (!save) return;
    _store();
    if (!local) {
      _save?.cancel();
      _save = Timer(const Duration(milliseconds: 600), _push);
    }
  }

  void _store() => Services.cache.write(_cacheKey, {
        'id': id,
        'local': local,
        'name': name,
        'date': DateFormat('yyyy-MM-dd').format(date),
        if (forDate != null) 'for_date': DateFormat('yyyy-MM-dd').format(forDate!),
        'part_of': ?partOf,
        'started_at': startedAt.toUtc().toIso8601String(),
        'paused_at': pausedAt?.toUtc().toIso8601String(),
        'rest_used': restUsed,
        'finished': finished,
        'reopened': reopened,
        'earlier': earlierSeconds,
        'sets': [for (final xs in sets) [for (final s in xs) s.toLocal()]],
        'extras': [for (final x in ex) if (x.isAdded) x.full],
        'order': [for (final x in ex) x.exId],
        'skipped': skipped.values.toList(),
        // a rest running now comes back after an app restart (G48)
        'rest': rest > 0
            ? {'ends': _restEnds?.toUtc().toIso8601String(), 'left': rest, 'max': restMax, 'paused': restPaused, 'i': restAt.$1, 'k': restAt.$2, 'from': _restFrom, 'extra': _extraNext, 'extra_name': _extraName, 'label': restLabel}
            : null,
      });

  /// The rest saved with the phone's copy of this workout, if it has not ended yet.
  void _restoreRest(Map snap) {
    final r = snap['rest'];
    if (r is! Map) return;
    final paused = r['paused'] == true;
    final ends = DateTime.tryParse('${r['ends']}')?.toLocal();
    final left = paused ? (r['left'] as num? ?? 0).toInt() : (ends == null ? 0 : (ends.difference(DateTime.now()).inMilliseconds / 1000).ceil());
    final i = (r['i'] as num? ?? 0).toInt(), k = (r['k'] as num? ?? -1).toInt();
    if (left <= 0 || i >= ex.length) {
      if (k >= 0 && i < sets.length && k < sets[i].length && ends != null && sets[i][k].restActual == null) {
        sets[i][k].restActual = math.max(0, (sets[i][k].restPlanned ?? 0)); // ran out while the app was closed
      }
      return;
    }
    rest = left;
    restMax = math.max(left, (r['max'] as num? ?? left).toInt());
    restPaused = paused;
    restAt = (i, k);
    _restFrom = (r['from'] as num? ?? elapsed).toInt();
    _restEnds = DateTime.now().add(Duration(seconds: left));
    _extraNext = (r['extra'] as num? ?? 0).toInt();
    _extraName = '${r['extra_name'] ?? ''}';
    restLabel = r['label'] is String ? r['label'] as String : null;
    restOpen = false;
    _alarm();
  }

  Map<String, dynamic> get _state => {
        'started_at': startedAt.toUtc().toIso8601String(),
        'paused_at': pausedAt?.toUtc().toIso8601String(),
        'sets': [for (final xs in sets) for (final s in xs) s.toApi()],
        'skipped': skipped.values.toList(),
        'order': [for (final x in ex) x.exId],
      };

  Future<void> _push() async {
    if (local || id == null) return;
    try {
      final r = await Services.outbox.enqueue('PUT', 'me/workouts/$id/state/', _state, tag: 'workout:state');
      if (r is Map) {
        // new sets get their server id (matched by the app's key)
        final ids = {for (final s in (r['sets'] as List? ?? const [])) '${(s as Map)['client_key']}': s['id']};
        for (final xs in sets) {
          for (final s in xs) {
            if (s.id == null && ids[s.key] != null) s.id = ids[s.key] as int?;
          }
        }
        if (!_gone) _store();
      }
    } on ApiError catch (e) {
      toast?.call('Could not save the workout', sub: e.message, kind: ToastKind.warn);
    }
  }

  // ─────────────────────────────── Every second: rest, hold

  void _second() {
    if (finished) return;
    if (!paused) {
      final h = hold;
      if (h != null) {
        if (h.$3 <= 1) {
          hold = null;
          final (i, k, _) = h;
          if (k < sets[i].length) {
            final v = shownVal(i, k, 0);
            tick(i, k, quiet: true);
            toast?.call('Hold done', sub: '${ex[i].name} · set ${k + 1} · ${v.round()} s', kind: ToastKind.ok);
          }
        } else {
          hold = (h.$1, h.$2, h.$3 - 1);
        }
      }
    }
    // The rest has its own Pause (rest sheet, notification): it runs on even when the workout clock is paused.
    // It used to wait for the workout clock, so a set ticked while the workout was paused showed 2:00 that never
    // moved, then jumped (Probid 29 Dec, Android: "set pura karta hoon to countdown nahi chalta").
    final ends = _restEnds;
    if (rest > 0 && !restPaused && ends != null) {
      rest = math.max(0, (ends.difference(DateTime.now()).inMilliseconds / 1000).ceil());
      restUsed += 1;
      if (rest > 0 && rest <= 3) WorkoutFeel.restCountdown();
      if (rest == 0 && _extraNext > 0) {
        WorkoutFeel.restOver();
        _beginExtra();
        toast?.call('$restLabel · ${clockText(rest)}', sub: 'Rest is over, the extra timer started', kind: ToastKind.info);
        changed();
      } else if (rest == 0) {
        _closeRest();
        WorkoutFeel.restOver();
        toast?.call('Rest is over', sub: 'Next: $nextUp', kind: ToastKind.info);
        changed();
      }
    }
    if (!_gone) LiveNotice.keep();
    notifyListeners();
  }

  // ─────────────────────────────── Notification (F34)

  void _notice() {
    if (_gone || !ready || finished) return;
    if (rest > 0) {
      LiveNotice.rest(
        title: 'Next: $nextUp',
        body: '${restPaused ? '${restLabel ?? 'Rest'} paused' : restLabel ?? 'Rest'} · ${clockText(rest)} left',
        endsAt: DateTime.now().add(Duration(seconds: rest)),
        total: math.max(restMax, rest),
        left: rest,
        paused: restPaused,
      );
      return;
    }
    if (ex.isEmpty) {
      LiveNotice.workout(title: name, body: 'Workout in progress', startedAt: startedAt, paused: paused);
      return;
    }
    // every set ticked: Finish workout / Return to workout (Probid 17 Nov, like Strong)
    if (sets.every((xs) => xs.every((s) => s.done))) {
      LiveNotice.workout(title: 'Workout finished', body: name, startedAt: startedAt, paused: paused, actions: const ['finish', 'back']);
      return;
    }
    final i = cur;
    final xs = sets[i];
    final k = xs.indexWhere((s) => !s.done);
    final left = xs.where((s) => !s.done).length;
    // the last exercise is done but an earlier one still has sets: say which one, Open
    final back = i < ex.length - 1 && exDone(ex.length - 1);
    if (back) {
      LiveNotice.workout(
        title: ex[i].name,
        body: '$left ${left == 1 ? 'set is' : 'sets are'} not done yet. Open this exercise to finish ${left == 1 ? 'it' : 'them'}',
        startedAt: startedAt,
        paused: paused,
        actions: const ['open'],
      );
      return;
    }
    // the set has an empty box (no value, nothing to fill it from): open the app to type it (like Strong)
    if (!canTick(i, k)) {
      LiveNotice.workout(title: ex[i].name, body: 'Add values to mark as complete (${k + 1} of ${xs.length})', startedAt: startedAt, paused: paused, actions: const ['open']);
      return;
    }
    LiveNotice.workout(title: ex[i].name, body: '${setLine(i, k)} (${k + 1} of ${xs.length})', startedAt: startedAt, paused: paused, actions: const ['complete_set']);
  }

  /// Notification → Finish workout: the logger opens and asks "Finish workout?".
  bool askFinish = false;

  /// Notification → Open: the logger shows this exercise (index), once.
  int? showEx;

  void _action(String a) {
    switch (a) {
      case 'open':
        showEx = cur;
        LiveNotice.onOpen?.call();
        notifyListeners();
      case 'back':
        LiveNotice.onOpen?.call();
      case 'finish':
        askFinish = true;
        LiveNotice.onOpen?.call();
        notifyListeners();
      case 'complete_set':
        final i = cur, k = sets[i].indexWhere((s) => !s.done);
        if (k >= 0 && canTick(i, k)) {
          tick(i, k);
        } else if (k >= 0) {
          WorkoutFeel.refused();
        }
      case 'rest_pause':
        if (rest > 0) restToggle();
      case 'rest_skip':
        restSkip();
      case 'rest_add':
        if (rest > 0) restMore(30);
    }
  }

  // ─────────────────────────────── Values

  /// Column titles of an exercise (tracker F36, F42): KG · REPS, +KG · REPS for bodyweight, SEC, MIN · BPM.
  List<String> cols(TrainEx x) => switch (x.kind) {
        ExKind.cardio => ['MIN', 'BPM'],
        ExKind.time => ['SEC'],
        ExKind.weight => [x.bodyweight ? '+${U.w.toUpperCase()}' : U.w.toUpperCase(), 'REPS'],
      };

  /// Weight and minutes take decimals; reps, seconds and BPM are whole numbers.
  bool decimal(TrainEx x, int j) => (x.kind == ExKind.weight && j == 0) || (x.kind == ExKind.cardio && j == 0);

  static int _firstInt(String s, {bool max = false}) {
    final m = RegExp(r'\d+').allMatches(s).map((m) => int.parse(m.group(0)!)).toList();
    if (m.isEmpty) return 0;
    return max ? m.take(2).reduce(math.max) : m.first;
  }

  static num? _n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

  /// Value in column [j]: weight / reps, minutes / BPM, or seconds. A weight is in the client's unit (kg or lb,
  /// D-105): the boxes, placeholders, limits and steps all work in it; [_put] turns it back into kg.
  double? value(TrainEx x, WSet s, int j) => switch (x.kind) {
        ExKind.cardio => j == 0 ? (s.seconds == null ? null : s.seconds! / 60) : s.bpm?.toDouble(),
        ExKind.time => s.seconds?.toDouble(),
        ExKind.weight => j == 0 ? _wu(s.weight) : s.reps?.toDouble(),
      };

  /// Index of [k] among the working sets (warm-ups not counted), or -1 for a warm-up.
  int workIndex(int i, int k) {
    if (sets[i][k].wu) return -1;
    var n = 0;
    for (var m = 0; m < k; m++) {
      if (!sets[i][m].wu) n++;
    }
    return n;
  }

  /// Last time's set for this row (same working set number), for the Previous column (F37).
  Map<String, dynamic>? prevOf(int i, int k) {
    final x = ex[i], w = workIndex(i, k);
    if (w < 0 || w >= x.lastTime.length) return null;
    return x.lastTime[w];
  }

  /// "60 kg × 8", "BW+5 × 10", "45 s", "20 min · 132 bpm"; drop sets end with "(D)" (failure: see [prevFail]).
  String prevText(int i, int k) {
    final p = prevOf(i, k);
    if (p == null) return '';
    final x = ex[i];
    final t = x.setText(p);
    return p['type'] == 'drop' ? '$t (D)' : t;
  }

  /// Last time's set was a failure set: the Previous column adds a red "[F]" after the text (Strong, Probid 17 Nov).
  bool prevFail(int i, int k) => prevOf(i, k)?['type'] == 'failure';

  double? _prevVal(TrainEx x, Map<String, dynamic>? p, int j) {
    if (p == null) return null;
    return switch (x.kind) {
      ExKind.cardio => j == 0 ? (_n(p['seconds']) == null ? null : _n(p['seconds'])! / 60) : _n(p['bpm'])?.toDouble(),
      ExKind.time => _n(p['seconds'])?.toDouble(),
      ExKind.weight => j == 0 ? _wu((_n(p['weight_kg']) ?? (p['bw'] == true ? 0 : null))?.toDouble()) : _n(p['reps'])?.toDouble(),
    };
  }

  /// kg → the client's unit, kept to two decimals so a value read back compares equal.
  static double? _wu(double? kg) => kg == null ? null : double.parse(U.wOf(kg).toStringAsFixed(2));

  /// The grey placeholder of an empty box (tracker F36): the nearest set above with a value in this column (sets
  /// below never change it), else last time's same set, else the coach's target.
  double? placeholder(int i, int k, int j) {
    final x = ex[i], xs = sets[i], s = xs[k];
    for (var m = k - 1; m >= 0; m--) {
      final o = xs[m];
      if (o.wu != s.wu || (j == 0 && o.bw != s.bw)) continue;
      final v = value(x, o, j);
      if (v != null) return v;
    }
    if (s.wu) return null;
    // a Bodyweight set's KG box is the added load: empty means just body weight, never the kg of a set above
    if (x.kind == ExKind.weight && j == 0 && s.bw && !x.bodyweight) return null;
    final last = _prevVal(x, prevOf(i, k), j);
    switch (x.kind) {
      case ExKind.weight:
        if (j == 1) {
          final t = _firstInt(x.reps, max: true);
          return t > 0 ? t.toDouble() : last;
        }
        // last time's added load only from a real set (with reps): a half-filled old set (55 kg, no reps) became the
        // grey "+121.3 lb" and "Complete unfinished sets" saved it on every set (phone test 25 Dec)
        if ((s.bw || x.bodyweight) && _prevVal(x, prevOf(i, k), 1) == null) return null;
        return last ?? (s.bw ? null : _wu(x.targetKg));
      case ExKind.time:
        final t = _firstInt(x.reps);
        return t > 0 ? t.toDouble() : last;
      case ExKind.cardio:
        if (j == 0) {
          final t = _firstInt(x.reps);
          return last ?? (t > 0 ? t.toDouble() : null);
        }
        return last;
    }
  }

  /// What a tick saves for this box: the typed value, else the placeholder, else 0.
  double shownVal(int i, int k, int j) => value(ex[i], sets[i][k], j) ?? placeholder(i, k, j) ?? 0;

  void _put(TrainEx x, WSet s, int j, double? v) {
    switch (x.kind) {
      case ExKind.cardio:
        if (j == 0) {
          s.seconds = v == null ? null : (v * 60).round();
        } else {
          s.bpm = v?.round();
        }
      case ExKind.time:
        s.seconds = v?.round();
      case ExKind.weight:
        if (j == 0) {
          s.weight = v == null ? null : (U.kgOf(v) * 100).round() / 100;
        } else {
          s.reps = v?.round();
        }
    }
  }

  /// Limits per column, the same as the server's (`StateSetSerializer`).
  (double, double) limits(TrainEx x, WSet s, int j) => switch (x.kind) {
        ExKind.cardio => j == 0 ? (0, 1440) : (30, 250),
        ExKind.time => (0, 86400),
        ExKind.weight => j == 0 ? (s.bw ? U.wOf(-200) : 0, U.wOf(1000)) : (0, 1000),
      };

  /// Typed into a box (null = cleared, the placeholder shows again).
  void setValue(int i, int k, int j, double? v) {
    final x = ex[i], s = sets[i][k];
    if (v != null) {
      final (lo, hi) = limits(x, s, j);
      v = v.clamp(lo, hi).toDouble();
    }
    _put(x, s, j, v);
    changed();
  }

  /// Keypad − / +: one step from what the box shows.
  void stepValue(int i, int k, int j, int dir) {
    final x = ex[i];
    setValue(i, k, j, shownVal(i, k, j) + dir * stepOf(x, j));
  }

  double stepOf(TrainEx x, int j) => switch (x.kind) {
        ExKind.cardio => 1,
        ExKind.time => 5,
        ExKind.weight => j == 1 ? 1 : (U.lb ? 5 : (x.equipment == 'kettlebell' ? 4 : (x.equipment == 'dumbbell' ? 2 : 2.5))),
      };

  void setRpe(int i, int k, double? v) {
    sets[i][k].rpe = v;
    changed();
  }

  /// A set can be ticked only when every box shows a value (typed or placeholder). An empty KG on a
  /// bodyweight set is fine (Probid 17 Nov: the tick shakes when KG is empty, like Strong).
  bool canTick(int i, int k) {
    final x = ex[i], s = sets[i][k];
    if (s.done) return true;
    for (var j = 0; j < cols(x).length; j++) {
      if (x.kind == ExKind.weight && j == 0 && (s.bw || x.bodyweight)) continue;
      // 0 kg / 0 reps / 0 s is not a set (Probid 27 Dec: "0 weight nahi lena chahiye, na hi 0 reps")
      final v = value(x, s, j) ?? placeholder(i, k, j);
      if (v == null || v <= 0) return false;
    }
    return true;
  }

  /// Fill every box with what it shows, so a tick saves what the client sees.
  void _fill(int i, int k) {
    final x = ex[i], s = sets[i][k];
    for (var j = 0; j < cols(x).length; j++) {
      if (value(x, s, j) == null) {
        final p = placeholder(i, k, j);
        _put(x, s, j, p ?? 0);
      }
    }
  }

  /// Number text of a value: "12", "12.5", "BW+5" never (the box shows the number, the header says +KG).
  String fmt(TrainEx x, int j, double v) {
    if (x.kind == ExKind.weight && j == 0) return U.trim(v, U.lb ? 1 : 2);
    if (x.kind == ExKind.cardio && j == 0) return kg((v * 10).round() / 10);
    return '${v.round()}';
  }

  String _bwLine(TrainEx x, double add) => add == 0 ? 'BW' : (add > 0 ? 'BW+${fmt(x, 0, add)}' : 'BW−${fmt(x, 0, -add)}');

  /// "60 kg × 5", "BW × 10", "45 s", "20 min · 130 bpm" for set [k] as it would be saved.
  String setLine(int i, int k) {
    final x = ex[i], s = sets[i][k];
    String t(int j) => fmt(x, j, shownVal(i, k, j));
    return switch (x.kind) {
      // the added load rounded like the logger's box (finish page said BW+121.25, the logger BW+121.3: 25 Dec)
      ExKind.weight => '${s.bw || x.bodyweight ? _bwLine(x, shownVal(i, k, 0)) : '${t(0)} ${U.w}'} × ${t(1)}',
      ExKind.time => '${t(0)} s',
      ExKind.cardio => '${t(0)} min${value(x, s, 1) != null ? ' · ${t(1)} bpm' : ''}',
    };
  }

  /// Previous tapped: this row takes last time's values (F37).
  void usePrev(int i, int k) {
    final x = ex[i], s = sets[i][k], p = prevOf(i, k);
    if (p == null || s.done) return;
    for (var j = 0; j < cols(x).length; j++) {
      _put(x, s, j, _prevVal(x, p, j));
    }
    if (x.kind == ExKind.weight) s.bw = p['bw'] == true || x.bodyweight;
    changed();
  }

  /// Previous is shown light while the row holds exactly last time's values; changing one brings it back (F37).
  bool prevUsed(int i, int k) {
    final x = ex[i], s = sets[i][k], p = prevOf(i, k);
    if (p == null) return false;
    var any = false;
    for (var j = 0; j < cols(x).length; j++) {
      final a = value(x, s, j), b = _prevVal(x, p, j);
      if (a == null) {
        if (b != null) return false;
        continue;
      }
      any = true;
      if (b == null || (a - b).abs() > 0.001) return false;
    }
    return any;
  }

  /// SET column: W / D / F, else the working set's number.
  String label(int i, int k) {
    final s = sets[i][k];
    if (s.kind != SetKind.normal && s.kind != SetKind.failure) return s.kind.letter;
    if (s.kind == SetKind.failure) return 'F';
    return '${workIndex(i, k) + 1}';
  }

  // ─────────────────────────────── Sets

  /// Tick or untick set [k] of exercise [i]. A tick saves the placeholders as the values (F36).
  /// Unticked sets that have something to save (a value or what the box shows), for the Finish sheet.
  int get openValid {
    var n = 0;
    for (var i = 0; i < ex.length; i++) {
      for (var k = 0; k < sets[i].length; k++) {
        if (!sets[i][k].done && canTick(i, k)) n++;
      }
    }
    return n;
  }

  /// Weight exercises with unticked sets that can't be completed because the weight or the reps is empty or 0:
  /// Complete unfinished sets leaves them out, so the Finish sheet names them ("11/14 sets", Goblet Squat, 26 Dec).
  List<({String name, int sets, String what})> get noWeight {
    final out = <({String name, int sets, String what})>[];
    for (var i = 0; i < ex.length; i++) {
      final x = ex[i];
      if (x.kind != ExKind.weight) continue;
      var w = 0, r = 0;
      for (var k = 0; k < sets[i].length; k++) {
        final s = sets[i][k];
        if (s.done || canTick(i, k)) continue;
        final kg = value(x, s, 0) ?? placeholder(i, k, 0), reps = value(x, s, 1) ?? placeholder(i, k, 1);
        final noKg = !(s.bw || x.bodyweight) && (kg == null || kg <= 0), noReps = reps == null || reps <= 0;
        if (noKg && noReps) continue; // an empty set: not started, nothing to say
        if (noKg) {
          w++;
        } else if (noReps) {
          r++;
        }
      }
      if (w > 0) out.add((name: x.name, sets: w, what: 'weight'));
      if (r > 0) out.add((name: x.name, sets: r, what: 'reps'));
    }
    return out;
  }

  /// Finish → "Complete unfinished sets" (Strong, Probid 17 Nov): every unticked set that has values is ticked as
  /// it shows, without rests or sounds.
  void completeOpen() {
    for (var i = 0; i < ex.length; i++) {
      final x = ex[i];
      for (var k = 0; k < sets[i].length; k++) {
        final s = sets[i][k];
        if (s.done || !canTick(i, k)) continue;
        _fill(i, k);
        s.done = true;
        s.doneAt = DateTime.now();
        s.at = elapsed;
        s.restPlanned = restFor(i, k) + extraFor(i, k).secs;
        final best = x.pr?['weight_kg'];
        final b = best is num ? best.toDouble() : double.tryParse('${best ?? ''}');
        s.pr = x.kind == ExKind.weight && !s.bw && !s.wu && b != null && (s.weight ?? 0) > b;
      }
    }
    _closeRest();
    changed();
  }

  void tick(int i, int k, {bool quiet = false}) {
    final x = ex[i], s = sets[i][k];
    final on = !s.done;
    // a set ticked while the workout clock is paused: the client is training again, so the clock goes on
    if (on && paused && !quiet) {
      startedAt = startedAt.add(DateTime.now().difference(pausedAt!));
      pausedAt = null;
    }
    if (on) {
      _fill(i, k);
      s.done = true;
      s.doneAt = DateTime.now();
      s.at = elapsed;
      lastActive = elapsed;
      final best = x.pr?['weight_kg'];
      final b = best is num ? best.toDouble() : double.tryParse('${best ?? ''}');
      s.pr = x.kind == ExKind.weight && !s.bw && !s.wu && b != null && (s.weight ?? 0) > b;
    } else {
      s.done = false;
      s.doneAt = null;
      s.at = null;
      s.pr = false;
    }
    hold = null;
    final all = exDone(i);
    final last = setsDone == setsAll && sets.every((xs) => xs.every((y) => y.done));
    if (on && x.inCircuit) s.restPlanned = null; // worked out again below for this tick
    final r = restFor(i, k), extra = extraFor(i, k);
    final round = on && x.inCircuit && roundDone(i, k);
    if (on) WorkoutFeel.setDone();
    if (on) s.restPlanned = r + extra.secs; // the timers this set had (0 = off): the coach sees them next to their plan
    if (on && r + extra.secs > 0 && !last) {
      // the rest sheet slides up from the bottom on tick; the top bar keeps the small timer (Probid 26 Nov)
      if (r > 0) {
        _beginRest(i, k, r, open: true, extra: extra.secs, extraName: extra.label);
      } else {
        _beginRest(i, k, extra.secs, open: true, label: extra.label);
      }
    } else if (on) {
      _closeRest();
    } else if (restAt == (i, k)) {
      _closeRest(); // unticked the set this rest belongs to
      s.restActual = null;
      s.restPlanned = null;
    }
    if (on && s.pr) {
      toast?.call('New best!', sub: '${x.name} · ${U.wt(s.weight!)} × ${s.reps}', kind: ToastKind.star);
    } else if (round && !quiet) {
      // a circuit's round is done on its own when its last exercise is ticked (tracker P)
      final n = rounds(i), allRounds = [for (var q = 0; q < n; q++) roundDone(i, q)].every((v) => v);
      final t = roundSeconds(i, k);
      toast?.call(allRounds ? '${x.circuitName} done' : 'Round ${k + 1} done',
          sub: [if (t != null) 'Round time ${clockText(t)}', if (!allRounds && r > 0) 'Rest ${restText(r)}, then round ${k + 2}'].join(' · '),
          kind: ToastKind.ok);
    } else if (on && x.inCircuit) {
      // in a circuit the next exercise follows; no "done" toast per exercise
    } else if (on && all && !quiet && !restOpen) {
      // with the rest timer open its Next card already says what follows; a toast there covered Skip / Edit
      // (phone test 23 Dec)
      final next = sets.indexWhere((xs) => xs.any((y) => !y.done));
      toast?.call('${x.name} done', sub: next >= 0 ? 'Next: ${ex[next].name}' : 'Last one. Finish when you are ready', kind: ToastKind.ok);
    }
    changed();
  }

  /// "Add set" (F36): a new row under the last one; its boxes show the last row's values as placeholders.
  void addSet(int i) {
    final x = ex[i], xs = sets[i];
    final last = xs.isEmpty ? null : xs.last;
    xs.add(WSet(key: const Uuid().v4(), exId: x.exId, peId: x.peId, number: (last?.number ?? 0) + 1, bw: last?.bw ?? x.bodyweight));
    _renumber(i);
    changed();
  }

  /// Use last time (set menu, F38): every set not ticked takes last time's values in order; extra past sets are added.
  void fillFrom(int i, List<Map<String, dynamic>> past, {String from = 'last time'}) {
    final work = [for (final p in past) if (p['is_warmup'] != true && p['wu'] != true && p['type'] != 'warmup') p];
    if (work.isEmpty) {
      toast?.call('Nothing from last time', sub: '${ex[i].name} has no past sets yet', kind: ToastKind.info);
      return;
    }
    final before = _snap();
    final x = ex[i], xs = sets[i];
    final open = xs.where((s) => !s.wu).toList();
    var filled = 0;
    for (var k = 0; k < math.max(open.length, work.length); k++) {
      final WSet s;
      if (k < open.length) {
        s = open[k];
      } else {
        s = WSet(key: const Uuid().v4(), exId: x.exId, peId: x.peId, number: xs.length + 1, bw: x.bodyweight);
        xs.add(s);
      }
      if (s.done) continue;
      final p = work[math.min(k, work.length - 1)];
      s.weight = WSet._d(p['weight_kg']);
      s.reps = WSet._i(p['reps']);
      s.seconds = WSet._i(p['seconds']);
      s.bpm = WSet._i(p['bpm']);
      s.bw = p['bw'] == true || p['is_bodyweight'] == true;
      s.kind = SetKind.of('${p['type'] ?? p['set_type'] ?? 'normal'}');
      filled += 1;
    }
    _renumber(i);
    if (filled == 0) {
      toast?.call('All sets are ticked', sub: 'Add a set to log more', kind: ToastKind.info);
      return;
    }
    toast?.call('Sets filled from $from', sub: '${x.name} · $filled ${filled == 1 ? 'set' : 'sets'}. Change any value, then tick', kind: ToastKind.ok, undo: () => _restore(before));
    changed();
  }

  /// Swipe left → delete, with Undo.
  void deleteSet(int i, int k) {
    final before = _snap();
    final x = ex[i];
    final s = sets[i].removeAt(k);
    videos.removeWhere((v) => v.setKey == s.key);
    _saveVideos();
    _renumber(i);
    toast?.call('Set deleted', sub: x.name, kind: ToastKind.del, undo: () => _restore(before));
    changed();
  }

  /// Set menu: Warm up / Drop set / Failure, or back to a work set when the same type is picked again.
  void setKind(int i, int k, SetKind kind) {
    final s = sets[i][k];
    s.kind = s.kind == kind ? SetKind.normal : kind;
    if (s.wu) s.pr = false;
    changed();
  }

  void toggleBw(int i, int k) {
    final s = sets[i][k];
    s.bw = !s.bw;
    s.weight = s.bw ? null : s.weight;
    changed();
  }

  void _renumber(int i) {
    for (final (n, s) in sets[i].indexed) {
      s.number = n + 1;
    }
  }

  void startHold(int i, int k) {
    _closeRest();
    hold = (i, k, shownVal(i, k, 0).round());
    notifyListeners();
  }

  void stopHold() {
    hold = null;
    toast?.call('Hold stopped', sub: 'Tick the set if you finished it', kind: ToastKind.info);
    notifyListeners();
  }

  // ─────────────────────────────── Focus metric (F40)

  /// Volume of the done working sets of exercise [i] (warm-ups never count, cardio never counts).
  double exVolume(int i) => ex[i].kind != ExKind.weight ? 0 : sets[i].fold(0.0, (a, s) => a + setVolume(s, circuit: ex[i].inCircuit));

  double _lastVolume(int i) {
    final x = ex[i];
    if (x.kind != ExKind.weight) return 0;
    var v = 0.0;
    for (final p in x.lastTime) {
      if (p['type'] == 'warmup') continue;
      final r = _n(p['reps'])?.toDouble() ?? 0, w = _n(p['weight_kg'])?.toDouble() ?? 0;
      v += ((p['bw'] == true ? (plan.bodyweight ?? 0) : 0) + w) * r;
    }
    return v;
  }

  int exReps(int i) => sets[i].where((s) => s.done && !s.wu).fold(0, (a, s) => a + (s.reps ?? 0));

  /// The chip text for metric [f] of exercise [i]: "557 kg", "+12%", "21 reps", "26.52 kg".
  String focusText(int i, FocusMetric f) {
    final fmt = NumberFormat.decimalPattern('en_IN');
    switch (f) {
      case FocusMetric.volume:
        return '${fmt.format(U.wOf(exVolume(i)).round())} ${U.w}';
      case FocusMetric.volumeUp:
        final last = _lastVolume(i);
        if (last == 0) return '+0%';
        final p = ((exVolume(i) - last) / last * 100).round();
        return '${p >= 0 ? '+' : ''}$p%';
      case FocusMetric.reps:
        return '${exReps(i)} reps';
      case FocusMetric.weightReps:
        final r = exReps(i);
        return '${r == 0 ? '0' : (U.wOf(exVolume(i)) / r).toStringAsFixed(2)} ${U.w}';
    }
  }

  void setFocus(int i, FocusMetric f) {
    focus[i] = f;
    notifyListeners();
    Services.outbox.enqueue('PUT', 'me/exercise-prefs/${ex[i].exId}/', {'focus_metric': f.api}, tag: 'exercise:pref').catchError((_) => null);
  }

  // ─────────────────────────────── Form videos (F41)

  Future<void> _loadVideos() async {
    final raw = await Services.cache.read(_videoKey);
    if (raw is! Map || '${raw['workout']}' != (id ?? 'local')) return;
    videos
      ..clear()
      ..addAll([for (final v in (raw['items'] as List? ?? const [])) ?PendingVideo.from(v)].where((v) => v.path.isNotEmpty && !v.path.startsWith('blob:')));
  }

  void _saveVideos() => Services.cache.write(_videoKey, {
        'workout': id ?? 'local',
        'items': [for (final v in videos) if (v.bytes == null) v.toJson()],
      });

  void pickVideo(int i, int k, {required String path, required String name, Uint8List? bytes}) {
    final s = sets[i][k];
    videos.removeWhere((v) => v.setKey == s.key);
    videos.add(PendingVideo(exId: s.exId, setKey: s.key, exName: ex[i].name, setLabel: label(i, k), path: path, name: name, bytes: bytes));
    _saveVideos();
    toast?.call('Video added', sub: '${ex[i].name} · set ${label(i, k)}. It goes to ${plan.coachFirst} when you finish', kind: ToastKind.ok);
    notifyListeners();
  }

  void removeVideo(PendingVideo v) {
    videos.remove(v);
    _saveVideos();
    notifyListeners();
  }

  /// After Finish: every picked video goes to the coach (needs the internet; the server already has the workout).
  Future<void> _sendVideos(Future<Uint8List> Function(String path) read) async {
    if (videos.isEmpty || id == null) return;
    var ok = 0;
    for (final v in [...videos]) {
      final xs = [for (final xs in sets) ...xs];
      final s = xs.where((s) => s.key == v.setKey).firstOrNull;
      try {
        final b = v.bytes ?? await read(v.path);
        await Services.api.upload<Map>('me/workouts/$id/form-video/',
            FormData.fromMap({'file': MultipartFile.fromBytes(b, filename: v.name), 'exercise': v.exId, 'set_number': ?s?.number}));
        filmed.add('${v.exId}:${s?.number}');
        videos.remove(v);
        ok += 1;
      } on ApiError catch (e) {
        toast?.call('Could not send a video', sub: '${v.exName}: ${e.field('file') ?? e.message}', kind: ToastKind.warn);
      } catch (_) {
        toast?.call('Could not send a video', sub: '${v.exName}: the file is no longer on the phone', kind: ToastKind.warn);
        videos.remove(v);
      }
    }
    _saveVideos();
    if (ok > 0) toast?.call(ok == 1 ? 'Form video sent' : '$ok form videos sent', sub: '${plan.coachFirst} will check your form', kind: ToastKind.ok);
    notifyListeners();
  }

  // ─────────────────────────────── Rest

  /// Starts a rest of [secs] after set [k] of exercise [i] (k = -1: started from the rest chip).
  void _beginRest(int i, int k, int secs, {bool open = true, int extra = 0, String extraName = '', String? label}) {
    _closeRest();
    _extraNext = extra;
    _extraName = extraName;
    restLabel = label;
    rest = secs;
    restMax = secs;
    restPaused = false;
    restOpen = open;
    restAt = (i, k);
    _restFrom = elapsed;
    _restEnds = DateTime.now().add(Duration(seconds: secs));
    _alarm();
  }

  /// The rest is over (ran out, skipped, or the next set was ticked): the set keeps what was really rested (G49).
  void _closeRest() {
    final (i, k) = restAt;
    if (_restEnds != null && k >= 0 && i < sets.length && k < sets[i].length) {
      sets[i][k].restActual = math.max(0, elapsed - _restFrom);
    }
    _restEnds = null;
    rest = 0;
    restOpen = false;
    restPaused = false;
    _extraNext = 0;
    _extraName = '';
    restLabel = null;
    LiveNotice.cancelRestDone();
  }

  /// The rest ran out and the coach planned an extra timer after it (M75): it starts by itself, in the same place,
  /// and the set's actual rest keeps counting from the first timer.
  void _beginExtra() {
    final secs = _extraNext;
    rest = secs;
    restMax = secs;
    restPaused = false;
    restLabel = _extraName.isEmpty ? 'Extra timer' : _extraName;
    _extraNext = 0;
    _extraName = '';
    _restEnds = DateTime.now().add(Duration(seconds: secs));
    _alarm();
  }

  /// "Rest is over" notification at the end time, so it rings with the app in the background (G48/G50).
  void _alarm() {
    final ends = _restEnds;
    if (ends == null || restPaused || finished) {
      LiveNotice.cancelRestDone();
      return;
    }
    LiveNotice.restDone(at: ends, next: nextUp, sound: WorkoutFeel.sound, vibrate: WorkoutFeel.haptics);
  }

  void restNow(int i, [int? secs]) {
    _beginRest(i, -1, secs ?? (rests[i].work > 0 ? rests[i].work : 90));
    notifyListeners();
  }

  /// Rest line tap → Start now: the rest after set [k] of exercise [i], [secs] long (its own rest when null).
  void restStart(int i, int k, [int? secs]) {
    final v = secs ?? restFor(i, k);
    _beginRest(i, k, v > 0 ? v : 90);
    changed();
  }

  /// Rest sheet → Change: the running rest becomes [v] long in all (what has passed stays passed), and the set it
  /// follows keeps [v] as its own rest.
  void restEdit(int v) {
    if (v <= 0) {
      restSkip();
      return;
    }
    final used = math.max(0, restMax - rest);
    restMax = v;
    rest = math.max(1, v - used);
    if (!restPaused) _restEnds = DateTime.now().add(Duration(seconds: rest));
    final (i, k) = restAt;
    if (restLabel == null && k >= 0 && i < sets.length && k < sets[i].length && !ex[i].restLocked) sets[i][k].rest = v;
    _alarm();
    changed();
  }

  void restMore([int s = 15]) {
    rest += s;
    restMax = math.max(restMax, rest);
    _restEnds = _restEnds?.add(Duration(seconds: s));
    _alarm();
    notifyListeners();
  }

  void restLess() {
    final cut = math.min(15, rest - 1);
    rest -= cut;
    _restEnds = _restEnds?.subtract(Duration(seconds: cut));
    _alarm();
    notifyListeners();
  }

  /// Back to the full time (rest sheet → Reset).
  void restReset() {
    rest = restMax;
    if (!restPaused) _restEnds = DateTime.now().add(Duration(seconds: rest));
    _alarm();
    notifyListeners();
  }

  void restToggle() {
    restPaused = !restPaused;
    // paused: the time left stays; resumed: a new end time from now
    _restEnds = DateTime.now().add(Duration(seconds: rest));
    _alarm();
    notifyListeners();
  }

  void restSkip() {
    _closeRest();
    WorkoutFeel.restSkipped();
    changed();
  }

  void restShow(bool open) {
    restOpen = open;
    notifyListeners();
  }

  /// "Squat (Barbell)" when its sets are left, "Finish the workout" when all are done.
  String get nextUp {
    final at = _nextAt;
    if (at == null) return 'Finish the workout';
    final (i, k) = at;
    return '${ex[i].name} · ${ex[i].inCircuit ? 'Round ${k + 1} · ' : ''}${setLine(i, k)}';
  }

  /// The rest sheet's Next up card: which exercise (its number in the list), and the set waiting there.
  ({int index, String name, String line, int setNo, int setsN, String unit})? get nextCard {
    final at = _nextAt;
    if (at == null) return null;
    final (i, k) = at;
    final ci = ex[i].inCircuit;
    return (index: i, name: ex[i].name, line: setLine(i, k), setNo: k + 1, setsN: ci ? rounds(i) : sets[i].length, unit: ci ? 'Round' : 'Set');
  }

  // ─────────────────────────────── Timer

  void pauseToggle() {
    if (paused) {
      startedAt = startedAt.add(DateTime.now().difference(pausedAt!));
      pausedAt = null;
      lastActive = elapsed;
    } else {
      pausedAt = DateTime.now();
    }
    toast?.call(paused ? 'Timer paused' : 'Timer running', sub: 'Workout time ${clockText(elapsed)}', kind: ToastKind.info);
    changed();
  }

  /// "Keep going" on "Still working out?": no toast after the sheet (Probid 17 Nov).
  void keepGoing() {
    lastActive = elapsed;
    notifyListeners();
  }

  int? get lastTickAt => _lastTick();

  // ─────────────────────────────── Restart / discard (with Undo)

  ({DateTime started, DateTime? paused, List<List<WSet>> sets, int restUsed}) _snap() =>
      (started: startedAt, paused: pausedAt, sets: [for (final xs in sets) [for (final s in xs) s.copy()]], restUsed: restUsed);

  void _restore(({DateTime started, DateTime? paused, List<List<WSet>> sets, int restUsed}) b) {
    startedAt = b.started;
    pausedAt = b.paused;
    sets = b.sets;
    restUsed = b.restUsed;
    changed();
  }

  void restart() {
    final before = _snap();
    for (final xs in sets) {
      for (final s in xs) {
        s.done = false;
        s.doneAt = null;
        s.at = null;
        s.pr = false;
      }
    }
    _closeRest();
    for (final xs in sets) {
      for (final s in xs) {
        s.restPlanned = null;
        s.restActual = null;
      }
    }
    startedAt = DateTime.now();
    pausedAt = null;
    restUsed = 0;
    hold = null;
    lastActive = 0;
    if (reopened) {
      // After "Log more sets" Restart starts the whole workout again (today only, Probid 17 Nov): the finished
      // part is gone too, so there is no Undo.
      reopened = false;
      earlierSeconds = 0;
      if (!local && id != null) {
        unawaited(Services.outbox.enqueue('POST', 'me/workouts/$id/restart/', {'fresh': true, 'started_at': startedAt.toUtc().toIso8601String()}, tag: 'workout:restart')
            .then((_) {}, onError: (_) {}));
      }
      toast?.call('Workout restarted', sub: 'The whole workout starts again from 0:00', kind: ToastKind.info);
    } else {
      toast?.call('Workout restarted', sub: 'Timer is running from 0:00', kind: ToastKind.info, undo: () => _restore(before));
    }
    changed();
  }

  /// Cancel workout: nothing is saved. After "Log more sets" the server keeps the finished workout as it was and
  /// drops only the sets added since.
  /// [all]: after "Log more sets" the whole workout goes, the finished part too (today only, Probid 17 Nov).
  Future<void> discard({bool all = false}) async {
    _tick?.cancel();
    _save?.cancel();
    _syncLater = false;
    if (!local && id != null) {
      try {
        await Services.outbox.enqueue('POST', 'me/workouts/$id/discard/', {if (all) 'all': true}, tag: 'workout:discard');
      } on ApiError catch (_) {}
      await drain();
    }
    await Services.cache.write(_cacheKey, null);
    await Services.cache.write(_videoKey, null);
    videos.clear();
    finished = true; // nothing more runs
    release();
  }

  /// Waits a moment for queued saves to reach the server, so the next page shows them.
  static Future<void> drain() async {
    for (var i = 0; i < 25 && Services.outbox.pending.value > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }

  // ─────────────────────────────── Finish

  /// Saves the workout. [at] finishes at that workout time (the last set) instead of now. [read] loads a picked
  /// video's file for the upload.
  Future<void> finish({int? at, Future<Uint8List> Function(String path)? read}) async {
    finalSeconds = at ?? elapsed;
    _closeRest();
    finished = true;
    hold = null;
    _tick?.cancel();
    _save?.cancel();
    _store();
    await LiveNotice.clear();
    liveRest.value = null;
    notifyListeners();
    final body = {'duration_seconds': finalSeconds, 'time_breakdown': breakdown};
    if (local) {
      // saved now (Probid 17 Nov: finish = saved); the effort and note can follow later
      try {
        final r = await _sendLocal();
        if (r is Map && r['id'] != null) {
          id = '${r['id']}';
          local = false;
        }
      } on ApiError catch (e) {
        toast?.call('Could not save the workout', sub: e.message, kind: ToastKind.warn);
      }
    } else {
      try {
        await Services.outbox.enqueue('PUT', 'me/workouts/$id/state/', _state, tag: 'workout:state');
        await Services.outbox.enqueue('POST', 'me/workouts/$id/finish/', body, tag: 'workout:finish');
      } on ApiError catch (e) {
        toast?.call('Could not save the workout', sub: e.message, kind: ToastKind.warn);
      }
    }
    await Services.cache.write(_cacheKey, null);
    saved.value++;
    if (read != null) unawaited(_sendVideos(read));
    unawaited(_count());
  }

  /// "That's workout 12!": how many workouts the client has finished (this one included).
  Future<void> _count() async {
    if (partOf != null) return; // the rest of an earlier workout is not a workout of its own
    try {
      await drain();
      final j = await Services.api.get<Map<String, dynamic>>('me/workouts/', query: {'page_size': 1, 'whole': '1'});
      final n = (j['count'] as num?)?.toInt();
      if (n != null && n > 0) {
        workoutNumber = local ? n + 1 : n;
        if (!_gone) notifyListeners();
      }
    } catch (_) {}
  }

  Map<String, int> get breakdown {
    final r = math.min(restUsed, finalSeconds);
    return {
      'active': math.max(0, finalSeconds - r),
      'rest': r,
      for (final (i, x) in ex.indexed)
        if (exTime(i) != null) 'pe:${x.peId}': exTime(i)!,
    };
  }

  /// Time on exercise [i]: from the last tick before it (or the start) to its last tick.
  int? exTime(int i) {
    final mine = [for (final s in sets[i]) if (s.done && s.at != null) s.at!];
    if (mine.isEmpty) return null;
    final first = mine.reduce(math.min);
    final before = [for (final xs in sets) for (final s in xs) if (s.done && s.at != null && s.at! < first) s.at!];
    return mine.reduce(math.max) - (before.isEmpty ? 0 : before.reduce(math.max));
  }

  /// kg × reps of one set, the same rule as the server (backend apps/common/calc.py `set_volume`, D-82):
  /// 0 for a warm-up, a set not done or no reps; a bodyweight set counts body weight + added load.
  /// kg × reps (calc.set_volume): a bodyweight set counts the body weight, except in a circuit (tracker P4).
  double setVolume(WSet s, {bool circuit = false}) {
    if (!s.done || s.wu || (s.reps ?? 0) == 0) return 0;
    final w = s.bw && !circuit ? (plan.bodyweight ?? 0) + (s.weight ?? 0) : (s.weight ?? 0);
    return w * s.reps!;
  }

  double get volume {
    var v = 0.0;
    for (var i = 0; i < ex.length; i++) {
      v += exVolume(i);
    }
    return v;
  }

  /// Personal bests set in this workout.
  int get prs => sets.fold(0, (a, xs) => a + xs.where((s) => s.done && s.pr).length);

  /// Finish card: "4 × Squat (Barbell)" and its best set "12 kg × 5" for each exercise with a done set.
  List<({String line, String best})> get summary => [
        for (final (i, x) in ex.indexed)
          if (sets[i].any((s) => s.done && !s.wu))
            (
              line: '${sets[i].where((s) => s.done && !s.wu).length} × ${x.name}',
              best: () {
                final done = [for (final (k, s) in sets[i].indexed) if (s.done && !s.wu) k];
                if (x.kind != ExKind.weight) return setLine(i, done.last);
                done.sort((a, b) => setVolume(sets[i][b]).compareTo(setVolume(sets[i][a])));
                return setLine(i, done.first);
              }(),
            ),
      ];

  /// "Save and send to Aman": effort and note.
  Future<bool> send() async {
    if (effort == 0) return false;
    sent = true;
    notifyListeners();
    if (local) {
      // saved offline and still on its way: the server has no id to send it to yet
      sent = false;
      toast?.call('Your workout is saved', sub: 'Send this to ${plan.coachFirst} from Train when you are online', kind: ToastKind.info);
      notifyListeners();
      return true;
    } else {
      try {
        await Services.outbox.enqueue('POST', 'me/workouts/$id/feedback/', {'effort': effort, 'note': note.trim()}, tag: 'workout:feedback');
        saved.value++;
      } on ApiError catch (_) {}
    }
    return true;
  }

  Future<dynamic> _sendLocal() async {
    _syncLater = false;
    return Services.outbox.enqueue(
        'POST',
        'me/workouts/sync/',
        {
          'date': DateFormat('yyyy-MM-dd').format(date),
          'program_day': plan.dayId,
          if (forDate != null) 'for_date': DateFormat('yyyy-MM-dd').format(forDate!),
          'name': name,
          'started_at': startedAt.toUtc().toIso8601String(),
          'finished_at': startedAt.add(Duration(seconds: finalSeconds)).toUtc().toIso8601String(),
          'duration_seconds': finalSeconds,
          'time_breakdown': breakdown,
          'effort': ?(effort == 0 ? null : effort),
          'note': note.trim(),
          'skipped': skipped.values.toList(),
          'sets': [
            for (final xs in sets)
              for (final s in xs)
                if (s.done) {...s.toApi()..remove('id')..remove('key'), 'done_at': s.doneAt?.toUtc().toIso8601String()},
          ],
        },
        tag: 'workout:sync');
  }
}
