import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/theme.dart';

/// "Body composition (estimated)" on a weekly check-in (client and coach, Probid 30 Nov): body fat worked out
/// from waist / neck (/ hips) and height with the US Navy formula, fat mass = weight × body fat %, lean mass =
/// weight − fat mass. Each number shows its change from the check-in before. [bc] is `body_comp` from
/// `me/submissions/<id>/` or `checkins/<id>/`; nothing is drawn when it is null.
class BodyCompCard extends StatelessWidget {
  const BodyCompCard(this.bc, {super.key, this.boxed = true});
  final Map? bc;
  final bool boxed;

  static double? _n(Object? v) => v is num ? v.toDouble() : null;
  static String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : (v * 10 == (v * 10).roundToDouble() ? v.toStringAsFixed(1) : v.toStringAsFixed(2));

  static const _names = {'waist': 'waist', 'neck': 'neck', 'hips': 'hips', 'height': 'height in the profile', 'sex': 'sex in the profile'};

  @override
  Widget build(BuildContext context) {
    final b = bc;
    if (b == null) return const SizedBox.shrink();
    final now = b['now'] as Map?, ch = b['change'] as Map?;
    final missing = [for (final m in (b['missing'] as List? ?? const [])) _names['$m'] ?? '$m'];
    if (now == null && missing.isEmpty) return const SizedBox.shrink();

    Widget cell(String label, String key, String unit, {required bool upIsGood}) {
      final v = _n(now?[key]), c = _n(ch?[key]);
      final good = c == null || c.abs() < .005 ? null : (upIsGood ? c > 0 : c < 0);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
        Text(v == null ? '—' : '${_f(v)}$unit', style: AppText.s(20, W.w8, tabular: true)),
        Text(label, style: AppText.s(12, W.w5, color: AppColors.muted)),
        if (c != null)
          Text(
            c.abs() < .005 ? 'No change' : '${c > 0 ? '+' : '−'}${_f(c.abs())}$unit',
            style: AppText.s(12, W.w7, tabular: true, color: good == null ? AppColors.text2 : (good ? AppColors.okText : AppColors.badText)),
          ),
      ]);
    }

    final when = DateTime.tryParse('${now?['date'] ?? ''}');
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
      Row(children: [
        Expanded(child: Text('BODY COMPOSITION (ESTIMATED)', style: AppText.s(11.5, W.w7, color: AppColors.muted, ls: .58))),
        if (when != null) Text(DateFormat('d MMM').format(when), style: AppText.s(12, W.w5, color: AppColors.muted)),
      ]),
      if (now != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(child: cell('Est. body fat', 'body_fat', '%', upIsGood: false)),
          Expanded(child: cell('Est. fat mass', 'fat_kg', ' kg', upIsGood: false)),
          Expanded(child: cell('Est. lean mass', 'lean_kg', ' kg', upIsGood: true)),
        ]),
      Text(
        now == null
            ? 'Add ${missing.join(', ')} to see body fat, fat mass and lean mass.'
            : '${ch == null ? 'Estimated with the US Navy formula.' : 'Change from ${DateFormat('d MMM').format(DateTime.tryParse('${(b['previous'] as Map?)?['date']}') ?? DateTime.now())}. US Navy formula.'} Lean mass is everything but fat, not only muscle.',
        style: AppText.s(12, W.w5, color: AppColors.muted, h: 1.4),
      ),
    ]);
    if (!boxed) return body;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: AppColors.caWebBg, borderRadius: AppRadius.all(AppRadius.card), border: Border.all(color: AppColors.line)),
      child: body,
    );
  }
}
