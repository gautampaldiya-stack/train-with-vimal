import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import '../theme/theme.dart';
import 'hover.dart';

/// One day of a [WeekDial].
class DialDay {
  const DialDay(this.date, {this.done = false, this.dashed = false, this.today = false, this.label});
  final DateTime date;

  /// Green tick under the date.
  final bool done;

  /// Dashed ring under the date (rest day / a day still to come).
  final bool dashed;

  /// The real today: reads "Today" and keeps a brand ring when another day is picked.
  final bool today;

  /// Screen reader words for the day.
  final String? label;
}

/// The week strip as a dial (Probid 10 Dec): no card, no border, no side margin. It runs from one screen edge to
/// the other on the page itself; the picked day sits in a dark round and both ends of the row melt away,
/// like the edge of a dial. Still one horizontal row; with more than seven days it swipes.
class WeekDial extends StatelessWidget {
  const WeekDial({super.key, required this.days, required this.selected, required this.onTap, this.controller, this.bleed = 16, this.ground});
  final List<DialDay> days;
  final int selected;
  final ValueChanged<int> onTap;

  /// For a strip longer than a week: scrolls it (see [offsetFor]).
  final ScrollController? controller;

  /// The page's side padding the dial grows over, so it touches both screen edges.
  final double bleed;

  /// The band's colour behind the days; the soft grey when not given (pages are white, Probid 10 Dec).
  final Color? ground;

  static const height = 84.0;
  static const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// Scroll offset that puts day [index] first, for a dial [width] wide (seven days show).
  static double offsetFor(int index, double width) => width / 7 * index;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final full = box.maxWidth + bleed * 2;
      final w = full / 7;
      Widget cell(int i) => SizedBox(width: w, child: _cell(i));
      return SizedBox(
        height: height,
        child: OverflowBox(
          minWidth: full,
          maxWidth: full,
          // A soft grey band behind the days on the white page (Probid 10 Dec, final): edge to edge, no round corners and no line. Left and
          // right it melts away; top and bottom only the last 8% is soft, so it has no hard edge like a card.
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              right: 0,
              top: -3,
              bottom: -3,
              child: IgnorePointer(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)], stops: [0, .16, .84, 1]).createShader(r),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [(ground ?? AppColors.sub).withValues(alpha: 0), (ground ?? AppColors.sub).withValues(alpha: .92), (ground ?? AppColors.sub).withValues(alpha: .92), (ground ?? AppColors.sub).withValues(alpha: 0)],
                        stops: const [0, .08, .92, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
            // both ends melt away, like the edge of a dial (Probid 10 Dec: a soft blur at the left and right end)
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(colors: [Color(0x1FFFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x1FFFFFFF)], stops: [0, .16, .84, 1]).createShader(r),
              child: days.length <= 7
                  ? Row(children: [for (var i = 0; i < days.length; i++) Expanded(child: _cell(i))])
                  : ListView.builder(
                      controller: controller,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemExtent: w,
                      itemCount: days.length,
                      itemBuilder: (_, i) => cell(i),
                    ),
            ),
            ),
          ]),
        ),
      );
    },
  );

  Widget _cell(int i) {
    final d = days[i];
    final on = i == selected;
    final Widget mark;
    if (d.done) {
      mark = Container(
        width: 14,
        height: 14,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.okSolid, shape: BoxShape.circle),
        child: const AppIcon(AppIcons.check, size: 9, color: AppColors.onAccent, stroke: 3),
      );
    } else if (d.dashed) {
      mark = Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(color: AppColors.line2, shape: BoxShape.circle),
      );
    } else {
      mark = Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(color: d.today ? AppColors.accent : AppColors.dayOff, shape: BoxShape.circle),
      );
    }
    return Semantics(
      button: true,
      selected: on,
      label: d.label ?? '${_wd[d.date.weekday - 1]} ${d.date.day}${d.done ? ', done' : ''}${d.today ? ', today' : ''}',
      child: Hover(
        onTap: () => onTap(i),
        builder: (_, h, _) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: [
            Text((d.today ? 'Today' : _wd[d.date.weekday - 1]).toUpperCase(), maxLines: 1, style: AppText.s(10, W.w7, color: on || d.today ? AppColors.accentText : AppColors.muted, ls: .4)),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: on ? 40 : 34,
              height: on ? 40 : 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? AppColors.text : (h ? AppColors.outlineHover : null),
                shape: BoxShape.circle,
                border: d.today && !on ? Border.all(color: AppColors.accent, width: 1.5) : null,
              ),
              child: Text('${d.date.day}', style: AppText.s(on ? 17 : 15, on ? W.w8 : W.w7, color: on ? AppColors.onInk : AppColors.text, tabular: true)),
            ),
            SizedBox(height: 14, child: Center(child: mark)),
          ],
        ),
      ),
    );
  }
}
