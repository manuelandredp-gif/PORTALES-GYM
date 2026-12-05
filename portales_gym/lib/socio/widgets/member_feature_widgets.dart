import 'package:flutter/material.dart';

const memberGold = Color(0xFFFFD21A);
const memberGreen = Color(0xFF16C784);

class MemberFeatureHero extends StatelessWidget {
  const MemberFeatureHero({
    super.key,
    required this.leading,
    required this.accent,
    required this.description,
    required this.image,
    this.imageAlignment = Alignment.centerRight,
  });
  final String leading, accent, description, image;
  final Alignment imageAlignment;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            image,
            fit: BoxFit.cover,
            alignment: imageAlignment,
            cacheWidth: 900,
            excludeFromSemantics: true,
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF080F13),
                  Color(0xD9080F13),
                  Color(0x22080F13),
                ],
                stops: [0, .48, 1],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 12, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: leading),
                    TextSpan(
                      text: accent,
                      style: const TextStyle(color: memberGold),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 10),
              FractionallySizedBox(
                widthFactor: .68,
                child: Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: Color(0xFFD0D7DB),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const SizedBox(
                width: 40,
                height: 3,
                child: ColoredBox(color: memberGold),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class MemberPanel extends StatelessWidget {
  const MemberPanel({
    super.key,
    required this.child,
    this.accent = false,
    this.flat = false,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final bool accent;
  final bool flat;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: flat && !accent ? Theme.of(context).colorScheme.surface : null,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: accent
            ? memberGold.withValues(alpha: .65)
            : const Color(0xFF42515A),
      ),
      gradient: flat && !accent
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: accent
                  ? const [Color(0xFF292710), Color(0xFF091116)]
                  : const [Color(0xFF13212A), Color(0xFF080F13)],
            ),
    ),
    child: Padding(padding: padding, child: child),
  );
}

class MemberShortcut extends StatelessWidget {
  const MemberShortcut({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.detail,
    this.accent = false,
    this.image,
    this.compact = false,
  });
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback onTap;
  final bool accent;
  final String? image;
  final bool compact;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: MemberPanel(
        accent: accent,
        padding: EdgeInsets.all(compact ? 10 : 14),
        child: Stack(
          children: [
            if (image != null &&
                Theme.of(context).brightness == Brightness.dark)
              PositionedDirectional(
                end: 0,
                top: 0,
                bottom: 0,
                width: 105,
                child: MemberCardPhoto(asset: image!, opacity: .45),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: memberGold, size: compact ? 20 : 24),
                SizedBox(width: compact ? 7 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: compact ? 14 : 16,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      if (detail != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          detail!,
                          style: const TextStyle(
                            color: Color(0xFFBEC8CE),
                            fontSize: 13,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class MemberShortcutPair extends StatelessWidget {
  const MemberShortcutPair({
    super.key,
    required this.first,
    required this.second,
  });
  final Widget first, second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) =>
        MediaQuery.textScalerOf(context).scale(14) > 20 || c.maxWidth < 280
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 12), second],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ),
  );
}

Future<void> showMemberPanel(
  BuildContext context,
  String title,
  Widget child,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: const Color(0xFF080F13),
  builder: (sheetContext) => FractionallySizedBox(
    heightFactor: .94,
    child: Scaffold(
      backgroundColor: const Color(0xFF080F13),
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(sheetContext),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: child,
        ),
      ),
    ),
  ),
);

class MemberCardPhoto extends StatelessWidget {
  const MemberCardPhoto({super.key, required this.asset, this.opacity = .85});
  final String asset;
  final double opacity;

  @override
  Widget build(BuildContext context) => ShaderMask(
    shaderCallback: (rect) => LinearGradient(
      begin: AlignmentDirectional.centerStart,
      end: AlignmentDirectional.centerEnd,
      colors: [
        Colors.transparent,
        Colors.black.withValues(alpha: opacity),
      ],
      stops: const [0, .85],
    ).createShader(rect, textDirection: Directionality.of(context)),
    blendMode: BlendMode.dstIn,
    child: Image.asset(
      asset,
      fit: BoxFit.cover,
      cacheWidth: 400,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}
