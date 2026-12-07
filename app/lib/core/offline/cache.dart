import 'dart:convert';

import 'package:sembast/sembast.dart';

import 'local_db.dart';

/// Last good answer for each GET, so screens open offline (stale-while-revalidate).
class ReadCache {
  final _store = stringMapStoreFactory.store('cache');

  /// A fresh, changeable copy: sembast hands back read-only maps, and pages change what they show at once (a meal
  /// marked eaten). On a page opened offline from this copy that threw "read only" and the tap was lost, while the
  /// toast already said "logged" (Probid 7 Dec 2026).
  Future<dynamic> read(String key) async {
    final r = await _store.record(key).get(await LocalDb.open());
    final v = r?['v'];
    return v == null ? null : jsonDecode(jsonEncode(v));
  }

  Future<void> write(String key, dynamic value) async =>
      _store.record(key).put(await LocalDb.open(), {'v': value, 't': DateTime.now().toIso8601String()});

  Future<void> clear() async => _store.delete(await LocalDb.open());
}
