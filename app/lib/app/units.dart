import 'services.dart';

/// The client's own units (More → Units & preferences, D-105). Everything is saved in kg, cm and ml; only what the
/// client sees and types is in their units. Staff always see kg / cm / L, so a coach screen that shares a widget with
/// the client app (exercise details, workout log) stays in kg.
abstract final class U {
  static const lbPerKg = 2.20462262, cmPerIn = 2.54, mlPerOz = 29.5735;

  static Me? get _me => Services.session.me;
  static bool get _client => _me != null && !_me!.isStaff;

  /// 'kg' or 'lb'.
  static String get w => _client ? _me!.unitWeight : 'kg';

  /// 'cm' or 'in'.
  static String get len => _client ? _me!.unitLength : 'cm';

  /// 'l' or 'oz'.
  static String get water => _client ? _me!.unitWater : 'l';

  static bool get lb => w == 'lb';
  static bool get inch => len == 'in';
  static bool get oz => water == 'oz';

  // ── weight

  /// kg → the client's weight unit (a number).
  static double wOf(num kg) => lb ? kg * lbPerKg : kg.toDouble();

  /// What the client typed (in their unit) → kg.
  static double kgOf(num v) => lb ? v / lbPerKg : v.toDouble();

  /// '60', '62.5', '135' — the number only, no unit. [places] is for kg; lb shows one decimal at most, so a weight
  /// typed in lb (kept as kg with two decimals) reads back the same.
  static String wNum(num? kg, {int places = 2}) => kg == null ? '' : trim(wOf(kg), lb ? 1 : places);

  /// '60 kg' / '135 lb'.
  static String wt(num? kg, {int places = 2}) => kg == null ? '—' : '${wNum(kg, places: places)} $w';

  /// '61.0 kg' / '134.5 lb' — always one decimal.
  static String wFixed(num kg) => '${wOf(kg).toStringAsFixed(1)} $w';

  /// '+1.2 kg' / '−0.5 lb'.
  static String wDelta(num kg) {
    final v = wOf(kg);
    return '${v < 0 ? '−' : '+'}${v.abs().toStringAsFixed(1)} $w';
  }

  // ── length

  static double lenOf(num cm) => inch ? cm / cmPerIn : cm.toDouble();
  static double cmOf(num v) => inch ? v * cmPerIn : v.toDouble();
  static String lenNum(num? cm, {int places = 1}) => cm == null ? '' : trim(lenOf(cm), places);

  /// '82 cm' / '32.3 in'.
  static String length(num? cm, {int places = 1}) => cm == null ? '—' : '${lenNum(cm, places: places)} $len';

  /// '170 cm' / '5 ft 7 in'.
  static String height(num? cm) {
    if (cm == null) return '—';
    if (!inch) return '${trim(cm, 1)} cm';
    final i = (cm / cmPerIn).round();
    return '${i ~/ 12} ft ${i % 12} in';
  }

  // ── water

  /// ml → the client's water unit (L or fl oz).
  static double waterOf(num ml) => oz ? ml / mlPerOz : ml / 1000;
  static double mlOf(num v) => oz ? v * mlPerOz : v * 1000;

  /// 'L' or 'fl oz'.
  static String get waterLabel => oz ? 'fl oz' : 'L';

  /// '2.5 L' / '85 fl oz'.
  static String waterText(num? ml) => ml == null ? '—' : '${oz ? waterOf(ml).round() : trim(waterOf(ml), 2)} $waterLabel';

  /// One glass: 250 ml or 8 fl oz.
  static int get glassMl => oz ? (8 * mlPerOz).round() : 250;

  /// 12.0 → '12', 12.34 → '12.34' (at most [places] decimals, no trailing zeros).
  static String trim(num v, int places) {
    var s = v.toStringAsFixed(places);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
    return s == '-0' ? '0' : s;
  }
}
