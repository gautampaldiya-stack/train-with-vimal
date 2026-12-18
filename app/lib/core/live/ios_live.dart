import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../theme/colors.dart';

/// iPhone Live Activity for the running workout (tracker AJ 1): the iPhone version of the Android ongoing
/// notification. Lock screen + Dynamic Island show the exercise, the set line, the workout clock and the rest
/// count down. The native side is `ios/Runner/LiveActivityPlugin.swift` (ActivityKit) and the look is the widget
/// extension in `ios/WorkoutLive/`. The clocks run on the iPhone itself (`Text(timerInterval:)`), so the activity
/// is updated only when the exercise, the set or the rest changes, like Android, and no push is needed.
///
/// Buttons on the activity (Complete set, rest Pause / Skip / +30 sec on iOS 17+; Open / Finish workout / Return to
/// workout open the app) come back through [onAction] with the same ids as the Android notification.
class IosLive {
  IosLive._();

  static const _ch = MethodChannel('twv/live_activity');
  static bool _hooked = false;
  static String? _last;

  static bool get on => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Wired by LiveNotice.init: a button id from the activity, and a tap on the activity itself.
  static void hook({required void Function(String action) onAction, required void Function() onOpen}) {
    if (!on || _hooked) return;
    _hooked = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'action') {
        final a = call.arguments as String? ?? '';
        if (a == 'tap') {
          onOpen();
        } else if (a.isNotEmpty) {
          onAction(a);
        }
      }
      return null;
    });
    // the native side holds a button pressed before the app was ready (e.g. iOS woke a closed app for it)
    _call('ready', const {});
  }

  static String get _brand => '#${(AppColors.accent.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  /// Between sets / workout clock. [startedAt] is the clock's base (pauses already taken out), as on Android.
  static Future<void> workout({required String title, required String body, required DateTime startedAt, bool paused = false, List<String> actions = const []}) =>
      _show({
        'kind': 'workout',
        'title': title,
        'body': body,
        'startedAt': startedAt.millisecondsSinceEpoch,
        'paused': paused,
        'elapsed': DateTime.now().difference(startedAt).inSeconds,
        'actions': actions,
      });

  /// Resting: "Next: Overhead press", the count down to [endsAt] and a bar of [total] seconds.
  static Future<void> rest({required String title, required String body, required DateTime endsAt, required int total, required int left, bool paused = false}) =>
      _show({
        'kind': 'rest',
        'title': title,
        'body': body,
        'endsAt': endsAt.millisecondsSinceEpoch,
        'total': total,
        'left': left,
        'paused': paused,
        'actions': const ['rest_pause', 'rest_skip', 'rest_add'], // rest_pause toggles: the label says Resume while paused
      });

  static Future<void> _show(Map<String, Object?> s) async {
    // same rule as Android: only a real change goes to the phone (the paused clock text changes every second)
    final key = '${s['kind']}|${s['title']}|${s['body']}|${s['startedAt'] ?? s['endsAt']}|${s['paused']}|${s['actions']}|${s['kind'] == 'rest' ? (s['left'] as int) ~/ 5 : ''}';
    if (key == _last) return;
    _last = key;
    await _call('show', {...s, 'brand': _brand});
  }

  static Future<void> clear() async {
    _last = null;
    await _call('end', const {});
  }

  static Future<void> _call(String m, Map<String, Object?> a) async {
    if (!on) return;
    try {
      await _ch.invokeMethod<void>(m, a);
    } on MissingPluginException {
      // an iPhone build without the Live Activity part (or a test run): nothing to show
    } catch (e) {
      debugPrint('Live Activity: $e');
    }
  }
}
