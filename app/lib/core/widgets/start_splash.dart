import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'twv_logo.dart';

/// Opening the app (Probid 7 Dec 2026: "smooth transition, thoda loading dikhe, logo ke neeche kuch likha ho"): the
/// phone's own splash (the logo) hands over to this one with the same logo in the middle, a small loading ring under
/// it and a line of text, while the first page loads behind it. Then it fades away, so the page never pops in.
class StartSplash extends StatefulWidget {
  const StartSplash({super.key, required this.child});
  final Widget child;

  /// Shown once per app start (a hot restart in debug shows it again).
  static bool _done = false;

  @override
  State<StartSplash> createState() => _StartSplashState();
}

class _StartSplashState extends State<StartSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);
  bool _gone = StartSplash._done;

  @override
  void initState() {
    super.initState();
    if (_gone) return;
    // long enough for the first page to load its data, short enough not to be in the way
    Future.delayed(const Duration(milliseconds: 1100), () async {
      if (!mounted) return;
      await _fade.reverse();
      StartSplash._done = true;
      if (mounted) setState(() => _gone = true);
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return widget.child;
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: FadeTransition(
          opacity: _fade,
          child: Material(
            color: AppColors.white,
            child: Semantics(
              label: 'Train With Vimal is opening',
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const TwvLogo(size: 128),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accent, backgroundColor: AppColors.line),
                  ),
                  const SizedBox(height: 18),
                  Text('Your coaching, every day', style: AppText.s(15, W.w7, color: AppColors.text)),
                  const SizedBox(height: 4),
                  Text('Train · Eat · Track', style: AppText.s(12.5, W.w5, color: AppColors.muted)),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
