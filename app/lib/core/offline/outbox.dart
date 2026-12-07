import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../api/api_error.dart';
import '../live/fresh.dart';
import 'local_db.dart';

/// Offline-first writes (decision D-07). Every client log goes in here first with its own
/// Idempotency-Key and the local time, then is sent in order. If the network is down it waits
/// and retries; the server replays the first answer for a repeated key, so nothing is doubled.
///
/// Probid 7 Dec 2026 ("log kiya, toast bola logged, par hua nahi, refresh se bhi nahi"): a write the server keeps
/// failing (5xx, [maxTries] times) or refuses after the page moved on is never dropped silently and never blocks the
/// writes behind it any more. It stays here as **not saved** ([failed]) with its message: the app shows a bar with
/// Retry / Discard and the phone gets a notification ([onFailed]). Writes still waiting are listed in [waiting], so
/// pages can show a "Saved offline" badge on what they belong to.
class Outbox {
  Outbox(this.api);
  final Api api;
  final _store = intMapStoreFactory.store('outbox');

  /// Writes waiting to be sent (not the failed ones).
  final pending = ValueNotifier<int>(0);
  final online = ValueNotifier<bool>(true);

  /// Waiting writes, oldest first (for "Saved offline" badges and the sync bar).
  final waiting = ValueNotifier<List<OutboxItem>>(const []);

  /// Writes that could not be saved: they wait for the person's Retry or Discard.
  final failed = ValueNotifier<List<OutboxItem>>(const []);

  /// A 5xx this many times in a row: stop trying on our own and ask the person.
  static const maxTries = 4;

  /// Called once for every write that becomes "not saved" (the app shows a phone notification).
  void Function(OutboxItem item)? onFailed;

  /// Called when a write could not go now and waits on the phone (the app says "Saved offline", never "logged").
  void Function(OutboxItem item)? onQueued;

  StreamSubscription? _sub;
  bool _flushing = false;
  bool _again = false;

  /// Queued writes whose caller is still waiting for the answer (see [enqueue]).
  final _callers = <int>{};
  Timer? _retry;
  int _backoff = 0;

  /// Listeners get each answer the server sends for a queued item (for screens to refresh).
  final _done = StreamController<OutboxResult>.broadcast();
  Stream<OutboxResult> get results => _done.stream;

  Future<void> start() async {
    await _count();
    _sub ??= Connectivity().onConnectivityChanged.listen((r) {
      online.value = !r.contains(ConnectivityResult.none);
      if (online.value) {
        _backoff = 0;
        flush();
      }
    });
    flush();
  }

  void dispose() {
    _sub?.cancel();
    _retry?.cancel();
  }

  /// Queues a write and tries to send it now. Returns the server answer if it went through,
  /// or null if it is saved for later.
  Future<dynamic> enqueue(String method, String path, Map<String, dynamic> data, {String? tag}) async {
    final db = await LocalDb.open();
    final body = {...data, 'logged_at': data['logged_at'] ?? DateTime.now().toIso8601String()};
    final item = {
      'key': const Uuid().v4(),
      'method': method,
      'path': path,
      'data': body,
      'tag': tag ?? path,
      'created': DateTime.now().toIso8601String(),
      'tries': 0,
    };
    final id = await _store.add(db, item);
    _callers.add(id);
    await _count();
    final completer = Completer<dynamic>();
    late StreamSubscription s;
    s = results.where((r) => r.id == id).listen((r) {
      s.cancel();
      if (!completer.isCompleted) completer.complete(r.error == null ? r.data : Future.error(r.error!));
    });
    await flush();
    _callers.remove(id);
    if (!completer.isCompleted) {
      s.cancel();
      final w = waiting.value.where((x) => x.id == id).firstOrNull;
      if (w != null) onQueued?.call(w);
      return null; // saved offline, will sync later
    }
    return completer.future;
  }

  Future<void> flush() async {
    if (_flushing) {
      _again = true; // a write queued while sending: go round once more, never leave it waiting for the timer
      return;
    }
    _flushing = true;
    try {
      do {
        _again = false;
        await _sendAll();
      } while (_again);
    } finally {
      _flushing = false;
      await _count();
    }
  }

  Future<void> _sendAll() async {
    final db = await LocalDb.open();
    while (true) {
      final rec = await _store.findFirst(db,
          finder: Finder(filter: Filter.isNull('failed'), sortOrders: [SortOrder(Field.key)]));
      if (rec == null) break;
      final v = rec.value;
      try {
        final res = await api.send('${v['method']}', '${v['path']}', v['data'], '${v['key']}');
        await _store.record(rec.key).delete(db);
        online.value = true; // the server answered, so we are back
        _backoff = 0;
        _done.add(OutboxResult(rec.key, '${v['tag']}', res, null, late: !_callers.contains(rec.key)));
      } on ApiError catch (e) {
        final tries = ((v['tries'] as int?) ?? 0) + 1;
        final serverDown = (e.status ?? 0) >= 500;
        if (e.offline || e.status == 401 || (serverDown && tries < maxTries)) {
          // no network, the login is being renewed, or a server hiccup: wait and try again
          if (e.offline) online.value = false;
          await _store.record(rec.key).update(db, {'tries': serverDown ? tries : (v['tries'] ?? 0)});
          _later();
          break;
        }
        final caller = _callers.contains(rec.key);
        if (caller && !serverDown) {
          // Refused while the page that sent it is still waiting: the page shows the message and puts its
          // screen back, so it is not kept.
          await _store.record(rec.key).delete(db);
        } else {
          // Nobody is looking (saved offline earlier), or the server kept failing: keep it as not saved.
          await _store.record(rec.key).update(db, {
            'tries': tries,
            'failed': {'message': e.shown, 'code': e.code, 'status': e.status ?? 0, 'at': DateTime.now().toIso8601String()},
          });
          await _count();
          final f = failed.value.where((x) => x.id == rec.key).firstOrNull;
          if (f != null) onFailed?.call(f);
        }
        _done.add(OutboxResult(rec.key, '${v['tag']}', null, e, late: !caller));
      }
    }
  }

  /// Next try: 10 s, 20 s, 40 s … up to 2 min (and at once when the network comes back).
  void _later() {
    _retry?.cancel();
    final secs = [10, 20, 40, 80, 120][_backoff.clamp(0, 4)];
    _backoff++;
    _retry = Timer(Duration(seconds: secs), flush);
  }

  Future<void> _count() async {
    final rows = await _store.find(await LocalDb.open(), finder: Finder(sortOrders: [SortOrder(Field.key)]));
    final w = <OutboxItem>[], f = <OutboxItem>[];
    for (final r in rows) {
      final it = OutboxItem(r.key, r.value);
      (it.isFailed ? f : w).add(it);
    }
    pending.value = w.length;
    if (!listEquals(waiting.value.map((x) => x.id).toList(), w.map((x) => x.id).toList())) waiting.value = w;
    if (!listEquals(failed.value.map((x) => '${x.id}${x.message}').toList(), f.map((x) => '${x.id}${x.message}').toList())) {
      failed.value = f;
    }
  }

  /// Writes still waiting to go whose tag starts with [prefix] (a screen keeps what it showed until they are sent).
  Future<bool> hasPending(String prefix) async => waiting.value.any((r) => r.tag.startsWith(prefix));

  /// True while a write to [pathPart] (e.g. `me/food/meals/12/`) for [day] (yyyy-MM-dd, optional) waits to be sent.
  bool waits(String pathPart, {String? day}) =>
      waiting.value.any((r) => r.path.contains(pathPart) && (day == null || r.day == null || r.day == day));

  /// Retry a write that was not saved: it goes back in the queue with a new key and is sent now.
  Future<void> retry(int id) async {
    final db = await LocalDb.open();
    final r = await _store.record(id).get(db);
    if (r == null) return;
    await _store.record(id).delete(db);
    // the same place in the line would put it before newer writes of the same thing: add it at the end
    await _store.add(db, {...r, 'key': const Uuid().v4(), 'tries': 0}..remove('failed'));
    _backoff = 0;
    await _count();
    await flush();
  }

  Future<void> retryAll() async {
    for (final f in [...failed.value]) {
      await retry(f.id);
    }
  }

  /// Give up on a write that was not saved.
  Future<void> discard(int id) async {
    await _store.record(id).delete(await LocalDb.open());
    await _count();
    _done.add(OutboxResult(id, 'discard', null, null, late: true));
    Fresh.ping('discard'); // the page showed it: put the server's copy back
  }

  Future<void> clear() async {
    await _store.delete(await LocalDb.open());
    await _count();
  }
}

/// One queued write, as the sync bar and the badges see it.
class OutboxItem {
  OutboxItem(this.id, this.v);
  final int id;
  final Map<String, Object?> v;
  String get path => '${v['path']}';
  String get method => '${v['method']}';
  String get tag => '${v['tag']}';
  Map get data => v['data'] as Map? ?? const {};
  Map? get _failed => v['failed'] as Map?;
  bool get isFailed => _failed != null;
  String get message => '${_failed?['message'] ?? ''}';
  DateTime? get created => DateTime.tryParse('${v['created']}');

  /// The day it belongs to (the `date` it was sent with), yyyy-MM-dd.
  String? get day {
    final d = data['date'];
    if (d is String && d.length >= 10) return d.substring(0, 10);
    return null;
  }

  /// "Lunch log", "Water", "Workout" … in plain words for the bar and the notification.
  /// Worth telling the person about (a log), not a background save such as the running workout's state.
  bool get loud => label != 'Change' && !tag.startsWith('workout:state') && !tag.startsWith('workout:pause') && !tag.startsWith('exercise:');

  String get label {
    final p = path;
    if (p.startsWith('me/food/meals/')) {
      final op = p.split('/').where((s) => s.isNotEmpty).last;
      return switch (op) {
        'eat' => 'Meal logged',
        'skip' => 'Meal skipped',
        'item' => 'Food logged',
        'unlog' || 'unskip' => 'Meal undone',
        'photo' || 'photo_add' => 'Meal photo',
        'portions' => 'Portion change',
        'swap' => 'Food swap',
        _ => 'Meal change',
      };
    }
    if (p.startsWith('me/food-log/water')) return 'Water';
    if (p.startsWith('me/food-log/copy')) return 'Copy yesterday';
    if (p.startsWith('me/food-log')) return method == 'DELETE' ? 'Food removed' : (data['replaces'] != null ? 'Food replaced' : 'Food added');
    if (p.startsWith('me/workouts')) return 'Workout';
    if (p.startsWith('me/submissions')) return 'Check-in';
    if (p.startsWith('me/habits')) return 'Habit';
    if (p.startsWith('me/supplements')) return 'Supplement';
    if (p.startsWith('me/weights')) return 'Weight';
    if (p.startsWith('me/measurements')) return 'Measurements';
    if (p.startsWith('me/photos')) return 'Progress photo';
    return 'Change';
  }

  /// Page to open for it.
  String get route {
    final p = path;
    if (p.startsWith('me/food')) return '/food';
    if (p.startsWith('me/workouts')) return '/train';
    if (p.startsWith('me/submissions')) return '/checkins';
    if (p.startsWith('me/habits') || p.startsWith('me/supplements')) return '/habits';
    if (p.startsWith('me/weights') || p.startsWith('me/measurements') || p.startsWith('me/photos')) return '/progress';
    return '/home';
  }
}

class OutboxResult {
  OutboxResult(this.id, this.tag, this.data, this.error, {this.late = false});
  final int id;

  /// Sent after the screen that queued it had moved on (saved offline, or left from an earlier run): nobody is
  /// waiting for this answer, so a refusal has to be shown by whoever listens.
  final bool late;
  final String tag;
  final dynamic data;
  final ApiError? error;
}
