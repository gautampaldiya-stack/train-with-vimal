import 'package:flutter_test/flutter_test.dart';
import 'package:twv/core/data/follow_up.dart';
import 'package:twv/features/client/checkins/checkins_model.dart';

// D-128: a reason under a low rating, a detail under a picked option, Yes / No as before.
void main() {
  test('followShows: yes / no, below a cut-off, an option picked', () {
    expect(followShows({'is': 'yes'}, true), isTrue);
    expect(followShows({'is': 'no'}, 'No'), isTrue);
    expect(followShows({'below': 8}, 7), isTrue);
    expect(followShows({'below': 8}, 8), isFalse);
    expect(followShows({'below': 8}, null), isFalse);
    expect(followShows({'below': 8}, 'Other: tired'), isFalse);
    expect(followShows({'has': 'Meditation'}, ['Sunlight', 'Meditation']), isTrue);
    expect(followShows({'has': 'Meditation'}, <String>[]), isFalse);
  });

  test('a follow-up shows inside its question, not as its own card', () {
    final rate = CkQ({'id': 1, 'text': 'Nutrition', 'type': 'scale', 'settings': {'uid': 'n', 'from': 1, 'to': 10}});
    final why = CkQ({'id': 2, 'text': 'Why?', 'type': 'short', 'required': true, 'settings': {'show_if': {'uid': 'n', 'below': 8}}});
    final acts = CkQ({'id': 3, 'text': 'Activities', 'type': 'multiple', 'options': ['Meditation', 'Water'], 'settings': {'uid': 'a'}});
    final mins = CkQ({'id': 4, 'text': 'Minutes?', 'type': 'short', 'settings': {'show_if': {'uid': 'a', 'has': 'Meditation'}}});
    final all = [rate, why, acts, mins];
    final ans = <int, Object?>{1: 9, 3: ['Water']};
    expect(shownQs(all, (q) => ans[q.id]).map((q) => q.id), [1, 3]);
    ans[1] = 6;
    ans[3] = ['Meditation'];
    final shown = shownQs(all, (q) => ans[q.id]);
    expect(shown.map((q) => q.id), [1, 2, 3, 4]);
    expect(topQs(shown).map((q) => q.id), [1, 3]);
    expect(kidsIn(shown, rate).map((q) => q.id), [2]);
    expect(kidsIn(shown, acts).map((q) => q.id), [4]);
  });
}
