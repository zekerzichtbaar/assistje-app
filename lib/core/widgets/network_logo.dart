import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Een team- of clublogo van de server: een SVG via flutter_svg, de rest via
/// [Image.network].
///
/// Een teamlogo kan een SVG zijn (TeamLogo in vogels3 bewaart een geüploade
/// SVG zoals hij is, en het Valleivogels-wapen is er een). [Image.network]
/// tekent geen SVG en viel dan terug op de initialen; vandaar deze wissel.
class NetworkLogo extends StatelessWidget {
  const NetworkLogo(
    this.url, {
    super.key,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.fallback,
    this.excludeFromSemantics = true,
  });

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;

  /// Wat er staat als het logo niet laadt; zonder: niets.
  final Widget? fallback;
  final bool excludeFromSemantics;

  /// Wijst [url] naar een SVG? Op het pad, dus met een `?v=…` erachter ook.
  static bool isSvg(String url) =>
      Uri.tryParse(url)?.path.toLowerCase().endsWith('.svg') ?? false;

  @override
  Widget build(BuildContext context) {
    final fallback = this.fallback ?? const SizedBox.shrink();
    if (isSvg(url)) {
      return SvgPicture.network(
        url,
        fit: fit,
        width: width,
        height: height,
        excludeFromSemantics: excludeFromSemantics,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return Image.network(
      url,
      fit: fit,
      width: width,
      height: height,
      excludeFromSemantics: excludeFromSemantics,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
