import 'dart:async';

import 'package:flutter/foundation.dart';

/// "Data may have changed, load again" for the client pages (Probid 7 Dec 2026: log food or fill a check-in on one
/// page, go back to Home, and Home, Food, Progress … must already show it, no manual refresh).
///
/// Pinged when any write went through (the API client and the outbox), when the server says this client's data
/// changed (`data_changed` from another device, `plan_updated` from the coach), when the app comes back to the
/// front, and when a not-saved write is discarded. Each page listens through [Fresh.on]: many pings close together
/// make one reload.
class Fresh {
  Fresh._();
  static final _c = StreamController<String>.broadcast();

  /// Why it was pinged: `write:<path>`, `server:<event>`, `resume`, `discard`.
  static Stream<String> get stream => _c.stream;

  static void ping(String why) {
    if (!_c.isClosed) _c.add(why);
  }

  /// Calls [reload] once things settle ([wait] after the last ping). [skip] drops pings a page does not care about
  /// (its own writes, which it already shows from the server's answer).
  static StreamSubscription<String> on(VoidCallback reload, {bool Function(String why)? skip, Duration wait = const Duration(milliseconds: 350)}) {
    Timer? t;
    late StreamSubscription<String> sub;
    sub = _c.stream.listen((why) {
      if (skip != null && skip(why)) return;
      t?.cancel();
      t = Timer(wait, reload);
    }, onDone: () => t?.cancel());
    return _FreshSub(sub, () => t?.cancel());
  }
}

/// Cancelling also drops a reload that was about to run (the page is gone).
class _FreshSub implements StreamSubscription<String> {
  _FreshSub(this._s, this._stop);
  final StreamSubscription<String> _s;
  final VoidCallback _stop;

  @override
  Future<void> cancel() {
    _stop();
    return _s.cancel();
  }

  @override
  Future<E> asFuture<E>([E? futureValue]) => _s.asFuture(futureValue);
  @override
  bool get isPaused => _s.isPaused;
  @override
  void onData(void Function(String data)? handleData) => _s.onData(handleData);
  @override
  void onDone(void Function()? handleDone) => _s.onDone(handleDone);
  @override
  void onError(Function? handleError) => _s.onError(handleError);
  @override
  void pause([Future<void>? resumeSignal]) => _s.pause(resumeSignal);
  @override
  void resume() => _s.resume();
}
