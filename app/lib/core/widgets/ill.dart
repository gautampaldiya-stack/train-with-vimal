import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/colors.dart';

/// A board illustration (`assets/ill/*.svg`, `assets/welcome.svg`). On the dark theme its white and pale grey shapes
/// (walls, plants, a vase, paper) turn dark grey so the picture sits on the dark page instead of glaring (D-107).
/// People, skin and the brand blue keep their colours.
class Ill extends StatelessWidget {
  const Ill(this.asset, {super.key, this.width, this.height, this.fit = BoxFit.contain, this.alignment = Alignment.center});
  final String asset;
  final double? width, height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(asset,
      width: width, height: height, fit: fit, alignment: alignment, colorMapper: AppColors.isDark ? const _DarkIll() : null);
}

class _DarkIll extends ColorMapper {
  const _DarkIll();

  @override
  Color substitute(String? id, String elementName, String attributeName, Color color) {
    final h = HSLColor.fromColor(color);
    if (h.lightness < .74 || h.saturation > .3) return color;
    // white → 0.17, #ccc → 0.29: pale stays a little lighter than white, like on the light theme
    return h.withLightness(.17 + (1 - h.lightness) * .6).withSaturation(h.saturation * .5).toColor();
  }
}
