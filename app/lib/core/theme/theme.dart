import 'package:flutter/material.dart';

import 'colors.dart';
import 'text.dart';

export 'colors.dart';
export 'metrics.dart';
export 'motion.dart';
export 'text.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    primary: AppColors.accent,
    surface: AppColors.card,
    brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: AppColors.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: AppColors.hover,
    dividerColor: AppColors.line,
    textTheme: TextTheme(bodyMedium: AppText.body),
    textSelectionTheme: TextSelectionThemeData(cursorColor: AppColors.accent, selectionColor: AppColors.accentSoft),
    // the few Material tooltips open on a tap too, like AppTooltip (Probid 30 Nov: no hover on a phone)
    tooltipTheme: const TooltipThemeData(triggerMode: TooltipTriggerMode.tap, showDuration: Duration(seconds: 3)),
    // One thin rounded thumb in the list's own right gutter, no grey track, never over the rows' buttons
    // (Probid 2026-11-03). Lists that scroll inside a card leave 12 on the right for it.
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStatePropertyAll(4),
      radius: Radius.circular(99),
      thumbColor: WidgetStatePropertyAll(AppColors.lineHover),
      trackVisibility: WidgetStatePropertyAll(false),
      crossAxisMargin: 3,
      mainAxisMargin: 6,
    ),
  );
}
