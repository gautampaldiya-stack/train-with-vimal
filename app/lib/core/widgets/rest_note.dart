import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import '../theme/theme.dart';

/// One piece of news inside a card (a day's state, a booked session, a rest day): no box behind it, a soft
/// round icon, one strong line and a lighter line under it (Probid 11 Dec 2026: no grey or tinted boxes).
class CardLine extends StatelessWidget {
  const CardLine({super.key, required this.icon, required this.title, this.sub = '', this.bg, this.fg});
  final AppIconData icon;
  final String title, sub;

  /// The round behind the icon and the icon's colour (the brand's soft blue when not given).
  final Color? bg, fg;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg ?? AppColors.accentSoft, shape: BoxShape.circle),
          child: AppIcon(icon, size: 18, color: fg ?? AppColors.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: AppText.s(14, W.w7, color: AppColors.text, h: 1.3)),
            if (sub.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(sub, style: AppText.s(13, W.w5, color: AppColors.muted, h: 1.35)),
              ),
          ]),
        ),
      ]);
}

/// The words on a rest day (Home card, Train day card). A coach's own note comes as [note] and replaces both lines.
class RestNote extends StatelessWidget {
  const RestNote({super.key, this.note = '', this.title = 'Rest helps your muscles grow', this.sub = 'A short walk and some stretching is enough.'});
  final String note;

  /// The strong line and the lighter one under it (a rest day with the coach's light work has its own words).
  final String title, sub;

  @override
  Widget build(BuildContext context) {
    final own = note.trim().isNotEmpty;
    return CardLine(icon: AppIcons.moon, title: own ? note.trim() : title, sub: own ? '' : sub);
  }
}
