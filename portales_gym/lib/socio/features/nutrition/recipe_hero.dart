import 'package:flutter/material.dart';

import 'nutrition_design.dart';
import 'recipe_photo.dart';
import 'recipe_presentation.dart';

class RecipeHero extends StatelessWidget {
  const RecipeHero({super.key, required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NutritionBadge(
            label: 'Receta Fitness',
            icon: Icons.restaurant,
            filled: true,
          ),
          const SizedBox(height: 18),
          DecoratedBox(
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 3,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: RecipeTitle(name: data.recipe.name),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 18,
            runSpacing: 12,
            children: [
              RecipeMeta(
                icon: Icons.bar_chart_rounded,
                label: 'Dificultad',
                value: data.recipe.difficulty,
              ),
              RecipeMeta(
                icon: Icons.schedule_outlined,
                label: 'Tiempo',
                value: '${data.recipe.minutes} min',
              ),
              RecipeMeta(
                icon: Icons.room_service_outlined,
                label: 'Porciones base',
                value: data.portion,
              ),
            ],
          ),
        ],
      );
      final photo = ClipRRect(
        borderRadius: BorderRadius.circular(1000),
        child: RecipePhoto(
          recipe: data.recipe,
          height: constraints.maxWidth >= 600 ? 310 : 210,
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(
          children: [
            if (constraints.maxWidth < 350 || largeText) ...[
              photo,
              const SizedBox(height: 18),
              text,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 6, child: text),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipPath(
                            clipper: _GoldSlash(),
                            child: ColoredBox(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 10,
                            top: 12,
                          ),
                          child: photo,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      );
    },
  );
}

class _GoldSlash extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * .34, 0)
    ..lineTo(size.width * .48, 0)
    ..lineTo(size.width * .14, size.height)
    ..lineTo(0, size.height)
    ..close();
  @override
  bool shouldReclip(_GoldSlash oldClipper) => false;
}

class RecipeMeta extends StatelessWidget {
  const RecipeMeta({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: Theme.of(context).colorScheme.primary, size: 23),
      const SizedBox(width: 7),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(value, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    ],
  );
}

class RecipeTitle extends StatelessWidget {
  const RecipeTitle({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    final split = name.toLowerCase().lastIndexOf(' y ');
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: split < 0 ? name : name.substring(0, split)),
          if (split >= 0)
            TextSpan(
              text: name.substring(split),
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
        ],
      ),
      style: Theme.of(context).textTheme.headlineSmall
          ?.copyWith(fontSize: 26, height: 1.1, fontWeight: FontWeight.w800),
    );
  }
}

class RecipeNutrientRibbon extends StatelessWidget {
  const RecipeNutrientRibbon({super.key, required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context) => NutritionPanel(
    padding: EdgeInsets.zero,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns =
              constraints.maxWidth >= 500 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 24
              ? 4
              : 2;
          final cells = [
            (
              '${data.energy} kcal',
              data.hasExtras ? 'Porción + extras' : 'Por porción indicada',
              Icons.local_fire_department_outlined,
            ),
            ('${data.protein} g', 'Proteína', Icons.fitness_center),
            ('${data.carbs} g', 'Carbohidratos', Icons.grass),
            ('${data.fat} g', 'Grasas', Icons.water_drop_outlined),
          ];
          return Wrap(
            children: [
              for (var i = 0; i < cells.length; i++)
                SizedBox(
                  width: constraints.maxWidth / columns,
                  child: ColoredBox(
                    color: i == 0
                        ? Theme.of(context).colorScheme.primary
                        : Colors.transparent,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _NutrientCell(
                        value: cells[i].$1,
                        label: cells[i].$2,
                        icon: cells[i].$3,
                        highlighted: i == 0,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _NutrientCell extends StatelessWidget {
  const _NutrientCell({
    required this.value,
    required this.label,
    required this.icon,
    required this.highlighted,
  });
  final String value, label;
  final IconData icon;
  final bool highlighted;
  @override
  Widget build(BuildContext context) {
    final ink = highlighted
        ? Theme.of(context).colorScheme.onPrimary
        : Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: highlighted ? ink : Theme.of(context).colorScheme.primary,
          size: 25,
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: ink,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(label, style: TextStyle(color: ink, fontSize: 12)),
      ],
    );
  }
}
