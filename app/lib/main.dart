import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app/app.dart';
import 'app/app_theme.dart';
import 'app/router.dart';
import 'app/services.dart';
import 'core/home_widgets/home_widgets.dart';
import 'core/live/live_notice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Real paths (/join/AMAN-4821, /reset-password?token=…) so links in emails open the right page.
  // The web server must send every unknown path to index.html.
  usePathUrlStrategy();
  await _portraitOnPhones();
  Services.push.onOpen = (route) => appRouter.go(route); // tapped push → its page
  LiveNotice.onRoute = (route) => route.startsWith('/') ? appRouter.go(route) : null; // push shown while open
  // tapped home-screen widget → its page (D-125). After the next frame: a tap that started the app came before the
  // router's first page and was lost (the app opened on Home, phone test 25 Dec).
  HomeWidgets.onOpen = (route) {
    WidgetsBinding.instance.addPostFrameCallback((_) => appRouter.go(route));
    WidgetsBinding.instance.scheduleFrame();
  };
  await HomeWidgets.init();
  await Services.session.restore();
  await AppTheme.instance.init(); // light / dark and the brand colour before the first frame (D-107)
  runApp(const TwvApp());
}

/// Phones stay upright: turning the phone does not turn the app (Probid 2026-10-30). Tablets (shortest side 600 dp
/// and up) and the web still turn, their layouts are built for both.
Future<void> _portraitOnPhones() async {
  if (kIsWeb) return;
  final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
  if (view == null) return;
  final size = view.physicalSize / view.devicePixelRatio;
  if (size.shortestSide >= 600) return;
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
}
