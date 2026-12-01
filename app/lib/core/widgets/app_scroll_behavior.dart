import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// The app's scroll behaviour (Probid 1 Dec):
/// * a mouse wheel over a short sideways row (filter chips, tabs, the week strip) scrolls that row left / right,
///   the way a trackpad already does. Tall sideways areas (wide tables) keep the wheel for the page, and a row at
///   its end lets the page take the wheel again;
/// * on a computer a list that scrolls up / down gets its own gutter on the right while it has more to scroll, so
///   the scrollbar runs beside the rows and never over a row or its buttons.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  /// Rows up to this tall turn the wheel sideways; anything taller is content the page should scroll past.
  static const maxRowHeight = 140.0;

  /// Room for the thumb (4 thick + 3 margin in the theme) and a little air.
  static const gutter = 10.0;

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    if (axisDirectionToAxis(details.direction) == Axis.vertical) {
      final desktop = switch (getPlatform(context)) {
        TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows => true,
        _ => false,
      };
      return super.buildScrollbar(context, desktop ? _Gutter(child: child) : child, details);
    }
    final bar = super.buildScrollbar(context, child, details);
    // [context] is the Scrollable's own element, so its state gives the row's position.
    return Listener(onPointerSignal: (e) => _wheel(context, e), child: bar);
  }

  static void _wheel(BuildContext context, PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !context.mounted) return;
    final dx = e.scrollDelta.dx, dy = e.scrollDelta.dy;
    if (dy == 0 || dy.abs() <= dx.abs()) return; // a sideways swipe: the row handles it itself
    final el = context is StatefulElement ? context : null;
    final st = el?.state;
    if (st is! ScrollableState) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.height > maxRowHeight) return;
    final p = st.position;
    if (!p.hasContentDimensions || !p.hasPixels) return;
    final delta = axisDirectionIsReversed(p.axisDirection) ? -dy : dy;
    final to = (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (to == p.pixels) return; // at its end: let the page scroll
    GestureBinding.instance.pointerSignalResolver.register(e, (ev) {
      if (!context.mounted) return;
      p.pointerScroll(delta);
      (ev as PointerScrollEvent).respond(allowPlatformDefault: false);
    });
  }
}

/// Leaves [AppScrollBehavior.gutter] free on the right only while the list has more to scroll. Adding it makes the
/// rows narrower (so taller) and removing it wider (so shorter), so it never flips back and forth.
class _Gutter extends StatefulWidget {
  const _Gutter({required this.child});
  final Widget child;
  @override
  State<_Gutter> createState() => _GutterState();
}

class _GutterState extends State<_Gutter> {
  bool _on = false;

  bool _metrics(ScrollMetricsNotification n) {
    if (n.depth != 0) return false;
    final on = n.metrics.maxScrollExtent > n.metrics.minScrollExtent;
    if (on != _on && mounted) setState(() => _on = on);
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: _metrics,
        child: Padding(padding: EdgeInsets.only(right: _on ? AppScrollBehavior.gutter : 0), child: widget.child),
      );
}
