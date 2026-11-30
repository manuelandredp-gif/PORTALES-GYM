import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// Feature-only palette. The rest of the member app and admin keep their theme.
class NutritionTheme extends StatelessWidget {
  const NutritionTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final colors = base.colorScheme.copyWith(
      primary: AppColores.acentoBrillante,
      onPrimary: AppColores.fondoProfundo,
      surface: AppColores.superficie1,
      onSurface: AppColores.texto,
      onSurfaceVariant: AppColores.textoClaro,
      outline: AppColores.textoApagado,
      outlineVariant: AppColores.superficie3,
    );
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: AppColores.fondoProfundo,
        colorScheme: colors,
        textTheme: base.textTheme
            .apply(bodyColor: AppColores.texto, displayColor: AppColores.texto)
            .copyWith(
              bodyMedium: base.textTheme.bodyMedium?.copyWith(
                fontSize: 15,
                color: AppColores.texto,
              ),
              bodySmall: base.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: AppColores.textoClaro,
              ),
            ),
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: AppColores.fondoProfundo,
          foregroundColor: AppColores.texto,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: base.cardTheme.copyWith(
          color: AppColores.superficie1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColores.superficie3),
          ),
        ),
        dividerColor: AppColores.superficie3,
      ),
      child: child,
    );
  }
}

class NutritionPage extends StatelessWidget {
  const NutritionPage({super.key, required this.children, this.controller});
  final List<Widget> children;
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(
            controller: controller,
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 28),
            children: children,
          ),
        ),
      ),
    ),
  );
}

class NutritionPanel extends StatelessWidget {
  const NutritionPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColores.superficie1, AppColores.fondoProfundo],
      ),
      border: Border.all(
        color: Theme.of(context).colorScheme.outline.withValues(alpha: .55),
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: padding, child: child),
    ),
  );
}

class NutritionSectionTitle extends StatelessWidget {
  const NutritionSectionTitle({
    super.key,
    required this.title,
    required this.icon,
    this.trailing,
  });
  final String title;
  final IconData icon;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?trailing,
      ],
    ),
  );
}

class NutritionBadge extends StatelessWidget {
  const NutritionBadge({
    super.key,
    required this.label,
    this.icon,
    this.filled = false,
  });
  final String label;
  final IconData? icon;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final gold = Theme.of(context).colorScheme.primary;
    final ink = filled ? Theme.of(context).colorScheme.onPrimary : gold;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: filled ? gold : Colors.transparent,
        border: Border.all(color: gold),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: ink),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
