import 'package:flutter/material.dart';

/// Valores semánticos exclusivos de la app móvil; el panel conserva su tema.
class MobileStyle extends ThemeExtension<MobileStyle> {
  const MobileStyle({
    required this.featureSurface,
    required this.featureInk,
    this.proteinColor = const Color(0xFF79D4BD),
    this.fatColor = const Color(0xFFFFAD83),
    this.pageInset = 18,
    this.sectionGap = 24,
    this.cardRadius = 18,
    this.featureRadius = 28,
  });
  final Color featureSurface, featureInk, proteinColor, fatColor;
  final double pageInset, sectionGap, cardRadius, featureRadius;
  static MobileStyle of(BuildContext context) {
    final value = Theme.of(context).extension<MobileStyle>();
    assert(value != null, 'Usa el tema móvil de Portales.');
    return value!;
  }

  @override
  MobileStyle copyWith({
    Color? featureSurface,
    Color? featureInk,
    Color? proteinColor,
    Color? fatColor,
    double? pageInset,
    double? sectionGap,
    double? cardRadius,
    double? featureRadius,
  }) => MobileStyle(
    featureSurface: featureSurface ?? this.featureSurface,
    featureInk: featureInk ?? this.featureInk,
    proteinColor: proteinColor ?? this.proteinColor,
    fatColor: fatColor ?? this.fatColor,
    pageInset: pageInset ?? this.pageInset,
    sectionGap: sectionGap ?? this.sectionGap,
    cardRadius: cardRadius ?? this.cardRadius,
    featureRadius: featureRadius ?? this.featureRadius,
  );
  @override
  MobileStyle lerp(MobileStyle? other, double t) {
    if (other == null) return this;
    double mix(double a, double b) => a + (b - a) * t;
    return MobileStyle(
      featureSurface: Color.lerp(featureSurface, other.featureSurface, t)!,
      featureInk: Color.lerp(featureInk, other.featureInk, t)!,
      proteinColor: Color.lerp(proteinColor, other.proteinColor, t)!,
      fatColor: Color.lerp(fatColor, other.fatColor, t)!,
      pageInset: mix(pageInset, other.pageInset),
      sectionGap: mix(sectionGap, other.sectionGap),
      cardRadius: mix(cardRadius, other.cardRadius),
      featureRadius: mix(featureRadius, other.featureRadius),
    );
  }
}
