import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../utils/app_colors.dart';

/// The Hungeri wordmark (assets/icons/hungeri_logo.svg, 648×240).
///
/// Set [onPrimary] when drawing on the amber brand colour: the logo's two
/// amber speed lines are then drawn in the wordmark's dark purple so they
/// don't vanish (same as the brand kit's "on saffron" variant).
class HungeriLogo extends StatelessWidget {
  final double height;
  final bool onPrimary;

  const HungeriLogo({super.key, required this.height, this.onPrimary = false});

  static const String asset = 'assets/icons/hungeri_logo.svg';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      asset,
      height: height,
      fit: BoxFit.contain,
      semanticsLabel: 'Hungeri',
      colorMapper: onPrimary ? const _OnPrimaryColors() : null,
    );
  }
}

class _OnPrimaryColors extends ColorMapper {
  const _OnPrimaryColors();

  static const _ink = Color(0xFF2A1538);

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) => color.toARGB32() == MyColors.primary ? _ink : color;
}
