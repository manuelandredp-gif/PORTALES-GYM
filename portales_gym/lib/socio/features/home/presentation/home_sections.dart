import 'package:flutter/material.dart';

import '../../../widgets/member_reference_layout.dart';
import 'home_weekly_goal.dart';

class WeeklyGoalCard extends StatelessWidget {
  const WeeklyGoalCard({super.key, required this.goal, required this.onTap});

  final WeeklyGoal? goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final value = goal;
    final ratio = value == null
        ? 0.0
        : (value.done / value.goal).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();
    final heading = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.track_changes_rounded,
          color: style.gold,
          size: style.unit(23),
        ),
        style.space(7),
        Flexible(
          child: Text(
            'Objetivo semanal',
            style: style.text(17, weight: FontWeight.w700, color: style.gold),
          ),
        ),
      ],
    );
    final count = DecoratedBox(
      decoration: BoxDecoration(
        color: style.background.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(style.unit(18)),
        border: Border.all(color: style.border, width: style.unit(.9)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: style.unit(9),
          vertical: style.unit(3),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              color: style.gold,
              size: style.unit(15),
            ),
            style.space(8),
            Flexible(
              child: Text(
                '${value?.done ?? '—'}/${value?.goal ?? '—'} entrenamientos',
                style: style.text(11.5, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );

    return MemberReferencePanel(
      key: const ValueKey('home-weekly-goal'),
      radius: 13.5,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: style.unit(79)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              style.unit(16),
              style.unit(9),
              style.unit(8),
              style.unit(9),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (style.largeText) ...[
                  heading,
                  style.gap(4),
                  count,
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: heading),
                      count,
                    ],
                  ),
                style.gap(1),
                Text(
                  value == null
                      ? 'Prepara tu plan para medir tu semana.'
                      : ratio == 1
                      ? '¡Meta cumplida esta semana!'
                      : 'Completa tus entrenamientos de la semana.',
                  style: style.text(12, color: style.muted),
                ),
                style.gap(4),
                if (value == null)
                  Text(
                    'Ver mi entrenamiento →',
                    style: style.text(12, color: style.gold),
                  )
                else
                  Padding(
                    padding: EdgeInsets.only(right: style.unit(5)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: style.border,
                                width: style.unit(.9),
                              ),
                              borderRadius: BorderRadius.circular(
                                style.unit(8),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                style.unit(8),
                              ),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: style.unit(9.5),
                                backgroundColor: style.dark
                                    ? const Color(0xFF25323A)
                                    : style.colors.surfaceContainerHighest,
                                color: style.gold,
                                semanticsLabel: 'Objetivo semanal',
                                semanticsValue: '$percent %',
                              ),
                            ),
                          ),
                        ),
                        style.space(17),
                        Text(
                          '$percent%',
                          style: style.text(14, weight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomeStat extends StatelessWidget {
  const HomeStat({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String value, label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return MemberReferencePanel(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: style.unit(89)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              style.unit(5),
              style.unit(6),
              style.unit(5),
              style.unit(7),
            ),
            child: Column(
              children: [
                Icon(icon, color: style.gold, size: style.unit(19)),
                style.gap(3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: style.text(20, weight: FontWeight.w700),
                  ),
                ),
                style.gap(2),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: style.text(11.75, color: style.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomeAccessCard extends StatelessWidget {
  const HomeAccessCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    required this.image,
  });

  final IconData icon;
  final String title, description, image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return MemberReferencePanel(
      key: ValueKey('home-access-$title'),
      radius: 12.5,
      child: Stack(
        children: [
          if (style.dark && !style.largeText)
            Positioned.fill(
              child: HomePhoto(asset: image, widthFactor: .67, opacity: .88),
            ),
          InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: style.unit(71)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  style.unit(15),
                  style.unit(7.5),
                  style.unit(31),
                  style.unit(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon == Icons.fitness_center)
                      style.dumbbell(21, style.gold)
                    else
                      Icon(icon, color: style.gold, size: style.unit(20)),
                    Text(
                      title,
                      style: style.text(14.5, weight: FontWeight.w700),
                    ),
                    style.gap(2),
                    Text(
                      description,
                      style: style.text(10, color: style.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: style.unit(6.5),
            bottom: style.unit(7.5),
            child: IgnorePointer(
              child: Container(
                width: style.unit(22),
                height: style.unit(22),
                decoration: BoxDecoration(
                  color: style.background.withValues(alpha: .6),
                  border: Border.all(
                    color: style.border,
                    width: style.unit(.8),
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chevron_right,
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

class HomePhoto extends StatelessWidget {
  const HomePhoto({
    super.key,
    required this.asset,
    required this.widthFactor,
    this.opacity = 1,
    this.alignment = Alignment.centerRight,
  });

  final String asset;
  final double widthFactor, opacity;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: FractionallySizedBox(
      widthFactor: widthFactor,
      heightFactor: 1,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => LinearGradient(
          colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: opacity),
          ],
          stops: const [0, .57],
        ).createShader(rect),
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: alignment,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class HomeShortcut extends StatelessWidget {
  const HomeShortcut({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return MemberReferencePanel(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: style.unit(52)),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: style.unit(3),
              vertical: style.unit(5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  backgroundColor: style.gold,
                  textColor: style.colors.onPrimary,
                  child: Icon(icon, color: style.gold, size: style.unit(19)),
                ),
                style.gap(2),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: style.text(12.5, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle(this.title, {super.key, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: style.unit(26)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: style.text(17.5, weight: FontWeight.w700),
            ),
          ),
          TextButton.icon(
            iconAlignment: IconAlignment.end,
            style: TextButton.styleFrom(
              foregroundColor: style.gold,
              padding: EdgeInsets.symmetric(horizontal: style.unit(3)),
              minimumSize: Size(0, style.unit(26)),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onTap,
            icon: Icon(Icons.arrow_forward, size: style.unit(16)),
            label: Text(
              'Ver detalles',
              style: style.text(12, weight: FontWeight.w700, color: style.gold),
            ),
          ),
        ],
      ),
    );
  }
}
