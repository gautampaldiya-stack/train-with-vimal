import 'package:flutter_test/flutter_test.dart';
import 'package:twv/features/client/train/train_model.dart';
import 'package:twv/features/library/programs/set_rests.dart';

/// Tracker M75: one set's own rest and an extra timer in the plan.
void main() {
  test('the client reads each set\'s own rest and extra timer', () {
    final x = TrainEx({
      'id': 1, 'sets': 3, 'reps': '8', 'rest_seconds': 90,
      'set_rests': [
        {'set': 2, 'rest': 120, 'extra': 60, 'extra_label': ' Walk '},
        {'set': 3, 'rest': null, 'extra': 30, 'extra_label': ''},
      ],
    }, 0);
    expect(x.setRests[1], isNull);
    expect(x.setRests[2], (rest: 120, extra: 60, label: 'Walk'));
    expect(x.setRests[3], (rest: null, extra: 30, label: ''));
    expect(TrainEx({'id': 1, 'sets': 3}, 0).setRests, isEmpty);
  });

  test('the builder sends only filled rows of sets the plan has', () {
    final v = [
      {'set': 1, 'rest': null, 'extra': null, 'extra_label': ''},
      {'set': 2, 'rest': 45, 'extra': 60, 'extra_label': 'Walk '},
      {'set': 4, 'rest': 30},
    ];
    expect(SetRest.toApi(v, 3), [
      {'set': 2, 'rest': 45, 'extra': 60, 'extra_label': 'Walk'},
    ]);
    expect(SetRest.summary(v, 3), 'Set 2: 45 s + 1 min Walk');
    expect(restCell({'sets': 3, 'rest_seconds': 90, 'set_rests': v}), 'Per set');
    expect(restCell({'sets': 3, 'rest_seconds': 90}), '90s');
  });
}
