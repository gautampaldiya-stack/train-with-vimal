import '../api/api_client.dart';

/// Web: browsers have no home-screen widgets.
class HomeWidgets {
  HomeWidgets._();

  /// A widget was tapped: open its page (`/train`, `/food?meal=12&eat=1` …).
  static void Function(String route)? onOpen;

  static Future<void> init() async {}

  static Future<void> start(Api api, {required String userId, required bool keep}) async {}

  static Future<void> refresh() async {}

  static Future<void> clear() async {}
}
