import 'package:flutter/material.dart';

import '../data/country_codes.dart';
import '../icons/app_icons.dart';
import '../theme/theme.dart';
import 'button.dart';
import 'hover.dart';
import 'input.dart';
import 'overlays.dart';
import 'responsive.dart';

/// Pick a country's phone code (Probid 1 Dec: every country, searchable by name or code). Returns the code.
Future<String?> showCountryPicker(BuildContext context, {String? current}) {
  var q = '';
  return showAppModal<String>(
    context,
    title: 'Country code',
    body: 'Search by country or code',
    icon: AppIcons.phone,
    width: 440,
    content: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final t = q.trim().toLowerCase().replaceAll(' ', '');
        final rows = [
          for (final c in countryCodes)
            if (t.isEmpty || c.$2.toLowerCase().replaceAll(' ', '').contains(t) || c.$1.contains(t.replaceAll('+', ''))) c,
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          AppSearchField(placeholder: 'India, +44, Dubai…', autofocus: !context.isPhone, onChanged: (v) => set(() => q = v)),
          SizedBox(
            height: 360,
            child: rows.isEmpty
                ? Center(child: Text('No country matches', style: AppText.s(13, W.w5, color: AppColors.muted)))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final (code, name, flag) = rows[i];
                      final on = code == current && name == countryOf(code).$2;
                      return Hover(
                        onTap: () => Navigator.of(ctx).pop(code),
                        builder: (_, h, _) => Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(color: on ? AppColors.accentSoft : (h ? AppColors.hover : null), borderRadius: AppRadius.all(8)),
                          child: Row(spacing: 10, children: [
                            Text(flag, style: const TextStyle(fontSize: 18)),
                            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.s(13.5, W.w6))),
                            Text(code, style: AppText.s(13, W.w7, color: on ? AppColors.accentText : AppColors.text2)),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ]);
      },
    ),
    actions: (ctx) => [AppButton('Cancel', onPressed: () => Navigator.of(ctx).pop())],
  );
}

/// The code box in front of a phone number: flag and code, tap to change.
class CountryCodeBox extends StatelessWidget {
  const CountryCodeBox(this.code, {super.key, required this.onTap, this.height = 40});
  final String code;
  final VoidCallback? onTap;
  final double height;
  @override
  Widget build(BuildContext context) => Hover(
        onTap: onTap,
        builder: (_, h, _) => Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.sub,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: h ? AppColors.lineHover : AppColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Text(countryOf(code).$3, style: const TextStyle(fontSize: 16)),
            Text(code, style: AppText.s(14, W.w7)),
            if (onTap != null) const AppIcon(AppIcons.chevronDown, size: 14, color: AppColors.muted),
          ]),
        ),
      );
}
