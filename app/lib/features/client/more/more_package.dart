import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/hover.dart';
import '../home/home_parts.dart';
import 'more_parts.dart';
import 'more_sheets.dart' show moDate;

/// My package on Profile / My account: one short row that opens the My package page (Probid 19 Dec 2026: the
/// package has its own page with Current, Upcoming and Past, not a long card on the profile). No money is shown.
///
/// [flat] = a section of the phone Profile page; otherwise a card (web My account).
class MoPackageCard extends StatelessWidget {
  const MoPackageCard(this.data, {super.key, required this.coachFirst, this.flat = false});

  /// `me/account/` → `package`: {current, next, history}.
  final Map data;
  final String coachFirst;
  final bool flat;

  static DateTime _d(Object? v) => DateTime.parse('$v');

  @override
  Widget build(BuildContext context) {
    final cur = data['current'] as Map?, next = data['next'] as Map?;
    final past = (data['history'] as List?)?.length ?? 0;
    final String line;
    if (cur != null) {
      final left = (cur['days_left'] as num?)?.toInt() ?? 0;
      line = '${cur['name']} · week ${cur['week']} of ${cur['weeks']} · ${left <= 0 ? 'ends today' : '$left days left'}';
    } else if (next != null) {
      line = 'Your plan starts on ${moDate(_d(next['start_date']))} · ${next['name']}';
    } else if (past > 0) {
      line = 'No package now · $past past';
    } else {
      line = 'No package yet. $coachFirst sets up your package and your plans come with it.';
    }
    final row = Hover(
      onTap: () => context.go('/package'),
      builder: (_, h, _) => Container(
        padding: EdgeInsets.symmetric(vertical: flat ? 4 : 0),
        color: h && flat ? AppColors.outlineHover : null,
        child: Row(spacing: 12, children: [
          MoIc(AppIcons.archive, tone: ChTone.blue, size: 36),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text('My package', style: flat ? AppText.s(16, W.w8) : AppText.s(15, W.w8)),
              Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.s(12.5, W.w5, color: AppColors.text2)),
            ]),
          ),
          if ('${cur?['status']}' == 'ending_soon') const MoPill('Ending soon', tone: ChTone.amber),
          AppIcon(AppIcons.chevronRight, size: 16, color: AppColors.chevron),
        ]),
      ),
    );
    if (flat) return row;
    return ChCard(gap: 12, children: [row]);
  }
}

/// A section title on a flat page (Profile): bold, a bit larger than `moSec`.
Widget moSecTitle(String t) => Text(t, style: AppText.s(16, W.w8));
