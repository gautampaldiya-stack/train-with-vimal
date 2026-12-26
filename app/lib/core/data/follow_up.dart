/// When a follow-up question shows (`Question.settings.show_if`, same rule as the server's `follow_matches`):
/// on a Yes / No answer ({"is": "yes" | "no"}), a rating under a cut-off ({"below": 8}; "Other: …" or no answer
/// keeps it closed) or an option picked ({"has": "Meditation"}, single or multiple choice; D-128).
bool followShows(Map cond, Object? answer) {
  final below = cond['below'];
  if (below is num) {
    final n = answer is num ? answer : (answer is bool ? null : num.tryParse('${answer ?? ''}'));
    return n != null && n < below;
  }
  final has = cond['has'];
  if (has != null) {
    final picked = answer is List ? answer : [answer];
    return picked.any((x) => x != null && '$x'.trim() == '$has');
  }
  final yes = answer == true || '$answer'.toLowerCase() == 'yes';
  final no = answer == false || '$answer'.toLowerCase() == 'no';
  return cond['is'] == 'no' ? no : yes;
}
