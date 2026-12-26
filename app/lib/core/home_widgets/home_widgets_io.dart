import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../api/api_client.dart';
import '../api/config.dart';
import '../live/fresh.dart';

/// Phone home-screen widgets (D-125). The app saves one snapshot for the widgets (`GET me/widget/`: today and
/// tomorrow) and redraws them:
/// - right after sign in, and again a moment after every write the app makes (logging food, water, a workout, a
///   check-in), after the server says the data changed (coach changed the plan) and when the app comes back to the
///   front (all of these are [Fresh] pings);
/// - with the app closed, the widgets fetch the same snapshot themselves about every 30 minutes with their own
///   widget key (`POST me/widget/token/`, dies with this login), see `android/.../widgets/`.
/// Sign out (or "Keep me logged in" off) wipes the key and the snapshot: the widgets say "Sign in to see your day".
///
/// Keys the native side reads (all strings): `twv_api` (API base), `twv_key`, `twv_uid`, `twv_json` (the snapshot),
/// `twv_saved_at` (ms since epoch), `twv_signed` ("1" / "0").
class HomeWidgets {
  HomeWidgets._();

  static const _androidPkg = 'com.trainwithvimal.app.widgets.';
  static const _android = ['TodayWidget', 'WaterWidget', 'WorkoutWidget', 'FoodWidget'];
  static const _ios = ['TwvToday', 'TwvWater', 'TwvWorkout', 'TwvFood'];
  static const appGroup = 'group.com.trainwithvimal.app';

  /// A widget was tapped: open its page (`/train`, `/food?meal=12&eat=1` …). Set in main().
  static void Function(String route)? onOpen;

  static Api? _api;
  static bool _on = false;
  static StreamSubscription<String>? _fresh;
  static StreamSubscription<String>? _clicks;

  static bool get _supported => Platform.isAndroid || Platform.isIOS;

  /// Once at app start: the iPhone shared storage, and widget taps (also the tap that opened the app).
  static Future<void> init() async {
    if (!_supported) return;
    try {
      if (Platform.isIOS) await HomeWidget.setAppGroupId(appGroup);
      _clicks ??= HomeWidget.launches<String>(routeOf).listen((r) => onOpen?.call(r), onError: (_) {});
    } catch (e) {
      debugPrint('Widgets: $e');
    }
  }

  /// The page a widget tap opens: `twvwidget://open?route=/food%3Fmeal%3D12%26eat%3D1`. Only app pages (a path).
  @visibleForTesting
  static String? routeOf(Uri u) {
    if (u.scheme != 'twvwidget') return null;
    final r = u.queryParameters['route'] ?? '/home';
    return r.startsWith('/') && !r.startsWith('//') ? r : '/home';
  }

  /// A signed-in client: the widget key (once per login), then the snapshot now and after every change.
  static Future<void> start(Api api, {required String userId, required bool keep}) async {
    if (!_supported) return;
    _api = api;
    if (!keep) return clear(); // "Keep me logged in" off: nothing stays on the home screen
    _on = true;
    _fresh ??= Fresh.on(() => unawaited(refresh()), skip: (why) => why == 'write:me/widget/token/', wait: const Duration(seconds: 2));
    try {
      await _save('twv_api', AppConfig.apiBase);
      final key = await HomeWidget.getWidgetData<String>('twv_key');
      final uid = await HomeWidget.getWidgetData<String>('twv_uid');
      if (key == null || key.isEmpty || uid != userId) {
        final r = await api.post<Map<String, dynamic>>('me/widget/token/');
        await _save('twv_key', '${r['token']}');
        await _save('twv_uid', userId);
      }
    } catch (e) {
      debugPrint('Widgets: no widget key yet ($e)'); // offline: the app still fills the widgets while it is open
    }
    await refresh();
  }

  /// Fetch the snapshot and redraw the widgets. Offline: the widgets keep the last one ("Updated 10:42").
  static Future<void> refresh() async {
    final api = _api;
    if (!_supported || !_on || api == null) return;
    try {
      final j = await api.get<Map<String, dynamic>>('me/widget/');
      await _save('twv_json', jsonEncode(j));
      await _save('twv_saved_at', '${DateTime.now().millisecondsSinceEpoch}');
      await _save('twv_signed', '1');
      await _redraw();
    } catch (e) {
      debugPrint('Widgets: kept the last data ($e)');
    }
  }

  /// Sign out: forget the key and the snapshot; the widgets ask to sign in.
  static Future<void> clear() async {
    if (!_supported) return;
    _on = false;
    await _fresh?.cancel();
    _fresh = null;
    try {
      for (final k in const ['twv_key', 'twv_uid', 'twv_json', 'twv_saved_at']) {
        await HomeWidget.saveWidgetData<String>(k, null);
      }
      await _save('twv_signed', '0');
      await _redraw();
    } catch (e) {
      debugPrint('Widgets: $e');
    }
  }

  static Future<void> _save(String k, String v) => HomeWidget.saveWidgetData<String>(k, v);

  static Future<void> _redraw() async {
    if (Platform.isAndroid) {
      for (final n in _android) {
        await HomeWidget.updateWidget(qualifiedAndroidName: '$_androidPkg$n');
      }
    } else {
      for (final k in _ios) {
        await HomeWidget.updateWidget(iOSName: k);
      }
    }
  }
}
