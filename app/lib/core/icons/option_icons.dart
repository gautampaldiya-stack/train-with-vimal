import 'app_icons.dart';

/// Icons a coach can put on a choice question's option (M76, Probid 30 Nov): only the app's own icons, so every
/// form looks the same. The name is stored in `Question.settings.opts[i].icon`.
const optionIcons = <String, AppIconData>{
  'target': AppIcons.target,
  'flame': AppIcons.flame,
  'dumbbell': AppIcons.dumbbell,
  'run': AppIcons.run,
  'steps': AppIcons.steps,
  'heart': AppIcons.heart,
  'heartPulse': AppIcons.heartPulse,
  'pulse': AppIcons.pulse,
  'scale': AppIcons.scale,
  'ruler': AppIcons.ruler,
  'trendUp': AppIcons.trendUp,
  'apple': AppIcons.apple,
  'food': AppIcons.food,
  'bowl': AppIcons.bowl,
  'water': AppIcons.water,
  'pill': AppIcons.pill,
  'moon': AppIcons.moon,
  'sun': AppIcons.sun,
  'clock': AppIcons.clock,
  'calendar': AppIcons.calendar,
  'home': AppIcons.home,
  'person': AppIcons.person,
  'team': AppIcons.team,
  'award': AppIcons.award,
  'star': AppIcons.star,
  'bolt': AppIcons.bolt,
  'shield': AppIcons.shield,
  'alert': AppIcons.alert,
  'check': AppIcons.check,
  'close': AppIcons.close,
  'flag': AppIcons.flag,
  'gift': AppIcons.gift,
  'mobile': AppIcons.mobile,
  'video': AppIcons.video,
  'globe': AppIcons.globe,
  'camera': AppIcons.camera,
};

AppIconData? optionIcon(Object? name) => name == null ? null : optionIcons['$name'];
