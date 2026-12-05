part of 'nutrition_screen.dart';

final _numberLabel = NumberFormat.decimalPattern('en_US');

String _shortDate(DateTime date) {
  const months = [
    'Ene',
    'Feb',
    'Mar',
    'Abr',
    'May',
    'Jun',
    'Jul',
    'Ago',
    'Sep',
    'Oct',
    'Nov',
    'Dic',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

class _NutritionHeader extends StatelessWidget {
  const _NutritionHeader({required this.onCalendar});

  final VoidCallback onCalendar;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return Padding(
      padding: EdgeInsets.only(left: style.unit(4), right: style.unit(3)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(style.unit(8)),
            child: Image.asset(
              'assets/images/logo.webp',
              width: style.unit(39),
              height: style.unit(39),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          style.space(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Comidas',
                  style: style.text(20, weight: FontWeight.w700, height: 1.04),
                ),
                Text(
                  'Nutrición que potencia tu entrenamiento',
                  style: style
                      .text(11.5, color: style.muted)
                      .copyWith(fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          style.space(6),
          QuickActionsButton(
            diameter: style.unit(36),
            iconSize: style.unit(22),
          ),
          style.space(10),
          SizedBox.square(
            dimension: style.unit(36),
            child: Material(
              color: style.panel,
              shape: CircleBorder(
                side: BorderSide(color: style.border, width: style.unit(.9)),
              ),
              clipBehavior: Clip.antiAlias,
              child: IconButton(
                tooltip: 'Abrir calendario de comidas',
                padding: EdgeInsets.zero,
                onPressed: onCalendar,
                icon: Icon(
                  Icons.calendar_today_outlined,
                  color: style.ink,
                  size: style.unit(19),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanWeek extends StatelessWidget {
  const _PlanWeek({
    required this.selected,
    required this.onChanged,
    required this.week,
  });

  final List<Map<String, dynamic>> week;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final first = nutritionWeekStart(selected);
    Widget arrow(int offset, String label, IconData icon) => SizedBox(
      width: style.unit(43),
      child: IconButton(
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          minimumSize: Size(0, style.unit(28.5)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        tooltip: label,
        onPressed:
            selected.weekday + offset < 1 || selected.weekday + offset > 7
            ? null
            : () => onChanged(selected.add(Duration(days: offset))),
        icon: Icon(icon, size: style.unit(19)),
      ),
    );

    return Column(
      children: [
        MemberReferencePanel(
          key: const ValueKey('nutrition-week'),
          radius: 16,
          child: IconTheme(
            data: IconThemeData(color: style.ink),
            child: Row(
              children: [
                arrow(-1, 'Día anterior', Icons.chevron_left),
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        color: style.ink,
                        size: style.unit(16),
                      ),
                      style.space(9),
                      Flexible(
                        child: Text(
                          'Semana actual · ${_shortDate(selected)}',
                          textAlign: TextAlign.center,
                          style: style.text(12, weight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                arrow(1, 'Día siguiente', Icons.chevron_right),
              ],
            ),
          ),
        ),
        style.gap(6),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: style.unit(8)),
          child: Row(
            spacing: style.unit(6.5),
            children: [
              for (var index = 0; index < 7; index++)
                Expanded(child: _day(style, first.add(Duration(days: index)))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _day(MemberReference style, DateTime date) {
    final active = DateUtils.isSameDay(date, selected);
    final day = week.where((day) => day['weekday'] == date.weekday).firstOrNull;
    final training = day?['training'] == true;
    final rest = day?['training'] == false && date.weekday >= DateTime.saturday;
    final icon = active && training
        ? Icons.fitness_center
        : rest
        ? Icons.hotel_outlined
        : null;
    final ink = active ? style.colors.onPrimary : style.ink;
    return Semantics(
      selected: active,
      label: 'Ver plan vigente el ${date.day}/${date.month}/${date.year}',
      child: FilledButton(
        onPressed: () => onChanged(date),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: style.unit(3)),
          minimumSize: Size(0, style.unit(50.5)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: active
              ? style.gold
              : style.dark
              ? const Color(0xFF151B1F)
              : style.panel,
          foregroundColor: ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(style.unit(11)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              const ['L', 'M', 'M', 'J', 'V', 'S', 'D'][date.weekday - 1],
              style: style.text(12, color: ink, weight: FontWeight.w600),
            ),
            if (icon == Icons.fitness_center)
              style.dumbbell(14, ink)
            else if (icon != null)
              Icon(icon, size: style.unit(14), color: ink)
            else
              style.gap(7),
            Text(
              '${date.day}',
              style: style.text(
                13.5,
                color: ink,
                weight: active ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NutritionTargets extends StatelessWidget {
  const _NutritionTargets({required this.plan, required this.onDetails});

  final NutritionPlan plan;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final gauge = _EnergyGauge(plan: plan);
    return MemberReferencePanel(
      key: const ValueKey('nutrition-targets'),
      border: style.gold.withValues(alpha: .80),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          if (style.dark && !style.largeText)
            Positioned(
              left: -style.unit(28),
              bottom: style.unit(3),
              height: style.unit(78),
              width: style.unit(76),
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  colors: [Colors.white, Colors.transparent],
                  stops: [.49, .98],
                ).createShader(rect),
                child: Image.asset(
                  'assets/images/recipes/garbanzos-en-bol-de-lentejas-y-pimiento-verde.webp',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          InkWell(
            onTap: onDetails,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: style.unit(129)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  style.unit(16),
                  style.unit(7),
                  style.unit(11),
                  style.unit(9),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.track_changes_rounded,
                          color: style.gold,
                          size: style.unit(29),
                        ),
                        style.space(8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tus platos frente a tu objetivo',
                                style: style.text(17, weight: FontWeight.w700),
                              ),
                              style.gap(3),
                              Text(
                                'Energía y macronutrientes del día',
                                style: style.text(12, color: style.muted),
                              ),
                            ],
                          ),
                        ),
                        if (!style.largeText) ...[style.space(5), gauge],
                      ],
                    ),
                    if (style.largeText) ...[
                      style.gap(5),
                      Center(child: gauge),
                    ],
                    style.gap(5),
                    Divider(
                      height: style.unit(5),
                      thickness: style.unit(.6),
                      color: style.border,
                    ),
                    style.gap(3),
                    Padding(
                      padding: EdgeInsets.only(
                        left: style.unit(30),
                        right: style.unit(5),
                      ),
                      child: Row(
                        spacing: style.unit(15),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _Macro(
                              icon: Icons.local_fire_department_rounded,
                              label: 'Proteínas',
                              actual: plan.actualProtein,
                              target: plan.targetProtein,
                            ),
                          ),
                          Expanded(
                            child: _Macro(
                              icon: Icons.grass_rounded,
                              label: 'Carbohidratos',
                              actual: plan.actualCarbs,
                              target: plan.targetCarbs,
                            ),
                          ),
                          Expanded(
                            child: _Macro(
                              icon: Icons.water_drop_outlined,
                              label: 'Grasas',
                              actual: plan.actualFat,
                              target: plan.targetFat,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

double _portion(double actual, double target) =>
    target > 0 ? (actual / target).clamp(0.0, 1.0) : 0;

class _EnergyGauge extends StatelessWidget {
  const _EnergyGauge({required this.plan});

  final NutritionPlan plan;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final actual = plan.actualKcal;
    final target = plan.targetKcal;
    final percent = target > 0 ? '${(100 * actual / target).round()}%' : '—';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: style.unit(82),
          height: style.unit(44),
          child: CustomPaint(
            painter: _GaugeArc(
              progress: _portion(actual, target),
              track: style.muted.withValues(alpha: .4),
              fill: style.gold,
            ),
            child: Align(
              alignment: const Alignment(0, .71),
              child: Text(
                percent,
                style: style.text(16, weight: FontWeight.w700),
              ),
            ),
          ),
        ),
        style.gap(3),
        Text(
          '${_numberLabel.format(actual.round())} / ${_numberLabel.format(target.round())} kcal',
          style: style.text(10.25, color: style.muted),
        ),
      ],
    );
  }
}

class _GaugeArc extends CustomPainter {
  const _GaugeArc({
    required this.progress,
    required this.track,
    required this.fill,
  });

  final double progress;
  final Color track, fill;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .087;
    final center = Offset(size.width / 2, size.height - stroke / 2);
    final oval = Rect.fromCircle(
      center: center,
      radius: size.width / 2 - stroke / 2,
    );
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(oval, -math.pi, math.pi, false, brush);
    if (progress == 0) return;
    brush.color = fill;
    canvas.drawArc(oval, -math.pi * progress, math.pi * progress, false, brush);
  }

  @override
  bool shouldRepaint(covariant _GaugeArc oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.fill != fill;
}

class _Macro extends StatelessWidget {
  const _Macro({
    required this.icon,
    required this.label,
    required this.actual,
    required this.target,
  });

  final IconData icon;
  final String label;
  final double actual, target;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: style.text(10, weight: FontWeight.w600)),
        style.gap(2),
        Text(
          '${actual.round()} g / ${target.round()} g',
          style: style.text(9.5, color: style.muted),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (style.largeText)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: style.gold, size: style.unit(17)),
              labels,
            ],
          )
        else
          Row(
            children: [
              Icon(icon, color: style.gold, size: style.unit(17)),
              style.space(7),
              Expanded(child: labels),
            ],
          ),
        style.gap(5),
        ClipRRect(
          borderRadius: BorderRadius.circular(style.unit(5)),
          child: LinearProgressIndicator(
            minHeight: style.unit(6.5),
            value: _portion(actual, target),
            backgroundColor: style.border.withValues(alpha: .65),
            color: style.gold,
            semanticsLabel: label,
          ),
        ),
      ],
    );
  }
}

class _MealHeading extends StatelessWidget {
  const _MealHeading({required this.title, required this.summary});

  final String title;
  final String? summary;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: style.unit(3)),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: style.unit(25)),
        child: Row(
          children: [
            Icon(Icons.restaurant, size: style.unit(21), color: style.gold),
            style.space(8),
            Expanded(
              child: Text(
                title,
                style: style.text(18, weight: FontWeight.w700),
              ),
            ),
            if (summary case final summary?)
              Flexible(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: style.gold,
                      size: style.unit(15),
                    ),
                    style.space(4),
                    Flexible(
                      child: Text(
                        summary,
                        textAlign: TextAlign.end,
                        style: style.text(12, color: style.muted),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    required this.meal,
    required this.date,
    required this.label,
    required this.isComplete,
    required this.onTap,
  });

  final PlannedMeal meal;
  final String date, label;
  final bool isComplete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return MemberReferencePanel(
      key: ValueKey('nutrition-meal-${meal.id}'),
      border: isComplete ? const Color(0xFF55BB73) : null,
      color: isComplete && style.dark ? const Color(0xFF172626) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: style.unit(72.5)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: style.unit(46),
                child: MealCompletion(meal: meal, date: date),
              ),
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!style.largeText)
                        SizedBox(
                          width: style.unit(86),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(style.unit(8)),
                            child: RecipePhoto(
                              recipe: meal.recipe,
                              height: style.unit(72),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: style.unit(11),
                            vertical: style.unit(4),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                label,
                                style: style.text(
                                  15.5,
                                  weight: FontWeight.w700,
                                  color: style.gold,
                                ),
                              ),
                              style.gap(2),
                              Text(
                                meal.recipe.name,
                                maxLines: style.largeText ? null : 2,
                                overflow: style.largeText
                                    ? null
                                    : TextOverflow.ellipsis,
                                style: style.text(12),
                              ),
                              style.gap(4),
                              Wrap(
                                spacing: style.unit(13),
                                runSpacing: style.unit(3),
                                children: [
                                  _info(
                                    style,
                                    Icons.local_fire_department_rounded,
                                    '${_numberLabel.format(meal.kcal.round())} kcal',
                                    color: style.gold,
                                  ),
                                  _info(
                                    style,
                                    Icons.schedule,
                                    '${meal.recipe.minutes} min',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(right: style.unit(10)),
                        child: Icon(
                          Icons.chevron_right,
                          size: style.unit(19),
                          color: style.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(
    MemberReference style,
    IconData icon,
    String text, {
    Color? color,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color ?? style.muted, size: style.unit(13)),
      style.space(4),
      Text(text, style: style.text(10.75, color: style.muted)),
    ],
  );
}

class _NutritionActions extends StatelessWidget {
  const _NutritionActions({
    required this.label,
    required this.onUpdate,
    required this.onRecipes,
  });

  final String label;
  final VoidCallback? onUpdate;
  final VoidCallback onRecipes;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(style.unit(12)),
    );
    final padding = EdgeInsets.symmetric(
      horizontal: style.unit(8),
      vertical: style.unit(5),
    );
    final minimum = Size(0, style.unit(38));
    final textStyle = style.text(13.5, weight: FontWeight.w700);
    final update = FilledButton.icon(
      key: const ValueKey('nutrition-update'),
      style: FilledButton.styleFrom(
        backgroundColor: style.gold,
        foregroundColor: style.colors.onPrimary,
        shape: shape,
        padding: padding,
        minimumSize: minimum,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: textStyle,
      ),
      onPressed: onUpdate,
      icon: Icon(Icons.autorenew_rounded, size: style.unit(19)),
      label: Text(label, textAlign: TextAlign.center),
    );
    final recipes = OutlinedButton.icon(
      key: const ValueKey('nutrition-recipes'),
      style: OutlinedButton.styleFrom(
        foregroundColor: style.ink,
        backgroundColor: style.panel,
        side: BorderSide(color: style.border, width: style.unit(1)),
        shape: shape,
        padding: padding,
        minimumSize: minimum,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: textStyle,
      ),
      onPressed: onRecipes,
      icon: Icon(Icons.menu_book_outlined, size: style.unit(19)),
      label: const Text('Explorar recetas', textAlign: TextAlign.center),
    );
    if (style.largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: style.unit(8),
        children: [update, recipes],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: style.unit(8),
        children: [
          Expanded(child: update),
          Expanded(child: recipes),
        ],
      ),
    );
  }
}
