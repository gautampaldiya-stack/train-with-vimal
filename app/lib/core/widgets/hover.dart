import 'package:flutter/material.dart';

import '../theme/motion.dart';

/// Tracks hover + press for custom-drawn controls (web hover states from the canvas). A tappable one also shrinks a
/// little while pressed; [pressScale] 1 turns that off.
///
/// Probid 30 Nov ("itna depth hota hai... btn me thoda kam, card na ho, row bhi mamulisa, stats bahut kam... native
/// app feel"): one .97 for everything made big cards and rows sink like buttons. With no [pressScale] the depth now
/// follows what was pressed, read from its size: buttons and chips a light .98, stat tiles barely (.993), full-width
/// rows very subtle (.996), cards (taller than 110) not at all, since their colour change is the feedback.
class Hover extends StatefulWidget {
  const Hover({super.key, required this.builder, this.onTap, this.cursor, this.enabled = true, this.pressScale});
  final double? pressScale;
  final Widget Function(BuildContext context, bool hovered, bool pressed) builder;
  final VoidCallback? onTap;
  final MouseCursor? cursor;
  final bool enabled;

  @override
  State<Hover> createState() => _HoverState();
}

class _HoverState extends State<Hover> {
  bool _h = false, _p = false, _f = false;
  double _scale = 1;

  /// The depth for what was pressed (see [Hover]).
  static double depthFor(Size? s) {
    if (s == null) return 1;
    if (s.height > 110) return 1; // card
    if (s.width > 240) return .996; // row
    if (s.height > 56) return .993; // stat tile
    return .98; // button, chip, icon button
  }

  void _down() => setState(() {
        _p = true;
        _scale = widget.pressScale ?? depthFor(context.size);
      });

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    // Keyboard on web (Probid 2 Dec): Tab / Shift+Tab reach every tappable, Enter or Space taps it, and the
    // keyboard focus shows the hover look. Always wrapped (enabled flips) so the tree below keeps its state.
    return FocusableActionDetector(
      enabled: active,
      mouseCursor: MouseCursor.defer,
      onShowFocusHighlight: (v) {
        if (v != _f) setState(() => _f = v);
      },
      // on the web Enter sends ButtonActivateIntent and Space ActivateIntent
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _key()),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => _key()),
      },
      child: _mouse(context, active),
    );
  }

  Object? _key() {
    if (widget.enabled) widget.onTap?.call();
    return null;
  }

  Widget _mouse(BuildContext context, bool active) {
    final lit = (_h || (_f && active)) && widget.enabled;
    return MouseRegion(
      cursor: active ? (widget.cursor ?? SystemMouseCursors.click) : MouseCursor.defer,
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = _p = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: active ? (_) => _down() : null,
        onTapUp: active ? (_) => setState(() => _p = false) : null,
        onTapCancel: active ? () => setState(() => _p = false) : null,
        onTap: active ? widget.onTap : null,
        child: HoverTapScope(
          active: active,
          child: active && widget.pressScale != 1
              ? AnimatedScale(
                  scale: _p ? _scale : 1,
                  duration: Motion.of(context, Motion.press),
                  curve: Motion.curve,
                  child: Builder(builder: (context) => widget.builder(context, lit, _p)),
                )
              : Builder(builder: (context) => widget.builder(context, lit, _p)),
        ),
      ),
    );
  }
}

/// Tells widgets inside a tappable [Hover] that the tap is already taken, so an [AppTooltip] inside a button
/// (AppButton's tooltip) does not take it to show itself: that made Preview / Publish do nothing (Probid 30 Nov).
class HoverTapScope extends InheritedWidget {
  const HoverTapScope({super.key, required this.active, required super.child});
  final bool active;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HoverTapScope>()?.active ?? false;

  @override
  bool updateShouldNotify(HoverTapScope old) => old.active != active;
}
