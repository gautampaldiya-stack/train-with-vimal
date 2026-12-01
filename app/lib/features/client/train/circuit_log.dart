import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import 'train_model.dart';

/// The program exercises that are in a circuit of a workout (its `circuits` from the API).
Set<int> circuitExerciseIds(Map j) => {
      for (final c in (j['circuits'] as List? ?? const []))
        for (final id in ((c as Map)['program_exercises'] as List? ?? const [])) (id as num).toInt(),
    };

/// A logged circuit round by round (tracker P6), the same in the client's history and the coach's log: the
/// circuit's name and plan, then for each round its time, every exercise's reps / weight (✓ or not done) and the
/// rest after it (planned by the coach vs what was rested).
class CircuitLog extends StatelessWidget {
  const CircuitLog(this.c, {super.key, this.body});
  final Map c;

  /// Body weight that day, for bodyweight sets ("BW (72 kg) × 12").
  final double? body;

  @override
  Widget build(BuildContext context) {
    final rounds = [for (final r in (c['rounds'] as List? ?? const [])) r as Map];
    final planned = (c['rounds_planned'] as num?)?.toInt() ?? rounds.length;
    final done = rounds.where((r) => r['done'] == true).length;
    final restEx = (c['rest_exercises'] as num?)?.toInt() ?? 0, restRd = (c['rest_rounds'] as num?)?.toInt() ?? 0;
    final plan = [
      '$planned ${planned == 1 ? 'round' : 'rounds'} planned',
      restEx > 0 ? '${restText(restEx)} between exercises' : 'no rest between exercises',
      if (restRd > 0) '${restText(restRd)} between rounds',
    ].join(' · ');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.ciTagBg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          color: AppColors.ciHead,
          child: Row(spacing: 10, children: [
            const AppIcon(AppIcons.repeat, size: 17, color: AppColors.ciText),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: 'CIRCUIT  ', style: AppText.s(10.5, W.w8, color: AppColors.ciText, ls: .8)),
                  TextSpan(text: '${c['name'] ?? 'Circuit'}'.isEmpty ? 'Circuit' : '${c['name']}', style: AppText.s(14.5, W.w8, color: AppColors.text)),
                  TextSpan(text: ' · $done of ${rounds.length} ${rounds.length == 1 ? 'round' : 'rounds'} done', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ])),
                Text(plan, style: AppText.s(12, W.w5, color: AppColors.text2)),
              ]),
            ),
          ]),
        ),
        for (final r in rounds) _round(r),
      ]),
    );
  }

  Widget _round(Map r) {
    final ok = r['done'] == true;
    final secs = (r['seconds'] as num?)?.toInt();
    final rp = (r['rest_planned'] as num?)?.toInt(), ra = (r['rest_actual'] as num?)?.toInt();
    final sets = [for (final s in (r['sets'] as List? ?? const [])) (s as Map).cast<String, dynamic>()];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 5, children: [
        Row(spacing: 8, children: [
          Text('Round ${r['round']}', style: AppText.s(13, W.w8)),
          if (ok) const AppIcon(AppIcons.check, size: 13, color: AppColors.ciText, stroke: 2.6),
          Expanded(
            child: Text(ok ? (secs == null ? 'Done' : clockText(secs)) : 'Not finished',
                textAlign: TextAlign.right, style: AppText.s(12.5, W.w7, color: ok ? AppColors.ciText : AppColors.muted, tabular: true)),
          ),
        ]),
        for (final s in sets)
          Row(spacing: 8, children: [
            Expanded(
              child: Text('${s['exercise_name'] ?? ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13, W.w5, color: s['done'] == true ? AppColors.text : AppColors.muted)),
            ),
            Text(s['done'] == true ? PastDetail.setText('${s['log_type'] ?? 'weight_reps'}', s, body: body) : 'Not done',
                style: AppText.s(13, W.w6, color: s['done'] == true ? AppColors.text : AppColors.muted, tabular: true)),
          ]),
        if (rp != null && rp > 0)
          Text(ra == null ? 'Rest ${clockText(rp)} planned' : 'Rest ${clockText(rp)} planned · ${clockText(ra)} rested',
              style: AppText.s(12, W.w5, color: AppColors.muted, tabular: true)),
      ]),
    );
  }
}
