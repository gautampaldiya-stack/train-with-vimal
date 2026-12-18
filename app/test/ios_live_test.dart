import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twv/core/live/live_notice.dart';

/// iPhone Live Activity (tracker AJ 1): the workout notification calls go to the native side with the same text
/// and button ids as Android, only real changes are sent, and buttons from the lock screen come back as actions.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('twv/live_activity');
  final calls = <MethodCall>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c);
      return null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
  });

  test('workout and rest go to the Live Activity, repeats are skipped, clear ends it', () async {
    final start = DateTime.now().subtract(const Duration(minutes: 5));
    await LiveNotice.workout(title: 'Squat', body: '60 kg × 5 (2 of 5)', startedAt: start, actions: const ['complete_set']);
    await LiveNotice.workout(title: 'Squat', body: '60 kg × 5 (2 of 5)', startedAt: start, actions: const ['complete_set']);
    expect(calls.where((c) => c.method == 'show'), hasLength(1));
    final a = calls.last.arguments as Map;
    expect(a['kind'], 'workout');
    expect(a['title'], 'Squat');
    expect(a['actions'], ['complete_set']);
    expect(a['startedAt'], start.millisecondsSinceEpoch);
    expect((a['brand'] as String).startsWith('#'), isTrue);

    await LiveNotice.rest(title: 'Next: Squat', body: 'Rest · 1:30 left', endsAt: DateTime.now().add(const Duration(seconds: 90)), total: 90, left: 90);
    final r = calls.last.arguments as Map;
    expect(r['kind'], 'rest');
    expect(r['actions'], ['rest_pause', 'rest_skip', 'rest_add']);

    await LiveNotice.clear();
    expect(calls.last.method, 'end');
  });

  test('a button on the lock screen reaches onAction, a tap reaches onOpen', () async {
    final got = <String>[];
    var opened = 0;
    LiveNotice.onAction = got.add;
    LiveNotice.onOpen = () => opened++;
    await LiveNotice.init();
    expect(calls.map((c) => c.method), contains('ready'));

    Future<void> send(String a) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
          ch.name,
          ch.codec.encodeMethodCall(MethodCall('action', a)),
          (_) {},
        );
    await send('complete_set');
    await send('tap');
    expect(got, ['complete_set']);
    expect(opened, 1);
  });
}
