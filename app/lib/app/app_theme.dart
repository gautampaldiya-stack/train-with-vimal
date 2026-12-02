import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/api/api_error.dart';
import '../core/theme/colors.dart';
import 'services.dart';

/// Light / dark and the gym's brand colour (D-107).
/// - Dark is for the client app only: More → Units & preferences → Appearance (Light / Dark / Like my phone,
///   `me.theme`); coach and admin pick it in My profile → Account → Appearance (part 2). Signed out (log in, join,
///   reset password) the app follows the phone.
/// - The brand colour is the admin's (Settings → Branding, `gym/` `accent_color`), on client and staff screens.
///   It is kept on the device so the app opens in it straight away.
/// A change swaps the colours in [AppColors] and rebuilds every widget, so no page needs to listen.
class AppTheme with WidgetsBindingObserver {
  AppTheme._();
  static final instance = AppTheme._();

  /// Bumped on every change; the app root rebuilds its ThemeData on it.
  final version = ValueNotifier<int>(0);

  Color? _brand;
  bool? _dark;
  Color? _shownBrand;

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final hex = await Services.cache.read('brand');
      if (hex is String) _brand = parseHex(hex);
    } catch (_) {}
    _apply(rebuild: false);
    Services.session.addListener(sync);
    refreshBrand();
  }

  /// The brand colour from `gym/` (public), saved for the next start.
  Future<void> refreshBrand() async {
    try {
      final g = await Services.api.get<Map<String, dynamic>>('gym/');
      setBrand('${g['accent_color'] ?? ''}');
    } on ApiError {
      // offline: keep the saved one
    }
  }

  /// Admin Settings → Branding applied, or a fresh `gym/`: "#2563EB".
  void setBrand(String hex) {
    final c = parseHex(hex);
    if (c == null) return;
    _brand = c;
    Services.cache.write('brand', hex.toUpperCase());
    sync();
  }

  static Color? parseHex(String hex) {
    final h = hex.replaceAll('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h)) return null;
    return Color(int.parse('FF$h', radix: 16));
  }

  bool get _phoneDark => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;

  /// What the person sees now.
  bool get wantDark {
    final me = Services.session.me;
    if (me == null) return _phoneDark;
    return switch (me.theme) { 'dark' => true, 'system' => _phoneDark, _ => false };
  }

  void sync() => _apply(rebuild: true);

  void _apply({required bool rebuild}) {
    final d = wantDark;
    if (d == _dark && _brand == _shownBrand) return;
    _dark = d;
    _shownBrand = _brand;
    AppColors.load(dark: d, brand: _brand);
    SystemChrome.setSystemUIOverlayStyle(d ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
    if (!rebuild) return;
    version.value++;
    // every widget reads its colours again
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }
      final root = WidgetsBinding.instance.rootElement;
      if (root != null) mark(root);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangePlatformBrightness() => sync();

  @visibleForTesting
  void reset() {
    _dark = null;
    _shownBrand = null;
  }
}
