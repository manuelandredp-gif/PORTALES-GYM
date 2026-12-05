import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The approved 900 px artwork is measured on a 450-unit portrait grid.
/// Tablets center that same grid and leave the space around it for the backdrop.
class MemberReference {
  MemberReference(BuildContext context)
    : theme = Theme.of(context),
      largeText = MediaQuery.textScalerOf(context).scale(12) > 15,
      width = math.min(
        450,
        MediaQuery.sizeOf(context).width -
            MediaQuery.paddingOf(context).horizontal,
      );

  final ThemeData theme;
  final double width;
  final bool largeText;

  double unit(double value) => value * width / 450;
  ColorScheme get colors => theme.colorScheme;
  bool get dark => theme.brightness == Brightness.dark;
  Color get background =>
      dark ? const Color(0xFF080E12) : colors.surfaceContainerLowest;
  Color get panel => dark ? const Color(0xFF101B22) : colors.surface;
  Color get border => dark ? const Color(0xFF455860) : colors.outlineVariant;
  Color get ink => dark ? const Color(0xFFF6F7F7) : colors.onSurface;
  Color get muted => dark ? const Color(0xFFC2C9CD) : colors.onSurfaceVariant;
  Color get gold => dark ? const Color(0xFFFFD21A) : colors.primary;

  TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.15,
  }) => TextStyle(
    fontFamily: theme.textTheme.bodyMedium?.fontFamily,
    fontSize: unit(size),
    fontWeight: weight,
    color: color ?? ink,
    height: height,
    letterSpacing: 0,
  );

  SizedBox gap(double height) => SizedBox(height: unit(height));
  SizedBox space(double width) => SizedBox(width: unit(width));

  Widget dumbbell(double size, Color color) => Transform.rotate(
    angle: -math.pi / 4,
    child: Icon(Icons.fitness_center, size: unit(size), color: color),
  );

  Widget viewport({required Widget child}) => Material(
    color: background,
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: SizedBox(width: width, child: child),
    ),
  );
}

class MemberReferencePanel extends StatelessWidget {
  const MemberReferencePanel({
    super.key,
    required this.child,
    this.radius = 14,
    this.border,
    this.color,
  });

  final Widget child;
  final double radius;
  final Color? border, color;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return Material(
      color: color ?? style.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(style.unit(radius)),
        side: BorderSide(color: border ?? style.border, width: style.unit(.9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
