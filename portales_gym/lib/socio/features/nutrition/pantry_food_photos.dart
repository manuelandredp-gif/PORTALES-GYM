import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'pantry_illustration_catalog.dart';
import 'pantry_photo_catalog.dart';

class PantryFoodPhoto extends StatelessWidget {
  const PantryFoodPhoto({super.key, required this.foodId});
  final String foodId;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final String? imageFolder;
    if (pantryPhotoCatalog.containsKey(foodId)) {
      imageFolder = 'pantry';
    } else if (pantryIllustrationIds.contains(foodId)) {
      imageFolder = 'pantry_illustrations';
    } else {
      imageFolder = null;
    }
    final fallback = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: colors.onSurfaceVariant,
        size: 21,
      ),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 54,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: imageFolder != null
              ? Image.asset(
                  'assets/images/$imageFolder/$foodId.webp',
                  fit: BoxFit.cover,
                  cacheWidth: 192,
                  errorBuilder: (_, _, _) => fallback,
                )
              : fallback,
        ),
      ),
    );
  }
}

class PantryPhotoCredits extends StatelessWidget {
  const PantryPhotoCredits({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.info_outline_rounded, size: 18),
    label: const Text('Créditos de las fotos'),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Créditos de las fotos'),
        content: SizedBox(
          width: 420,
          height: MediaQuery.sizeOf(context).height * .55,
          child: ListView.builder(
            itemCount: pantryPhotoCatalog.length + 1,
            itemBuilder: (_, index) {
              if (index == 0) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Fotografías adaptadas a miniaturas cuadradas. '
                    'Las miniaturas marcadas como Ilustración IA son recreaciones visuales. '
                    'El aspecto de algunas variedades regionales es aproximado.',
                  ),
                );
              }
              final credit = pantryPhotoCatalog.values.elementAt(index - 1);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      credit.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(credit.author),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => launchUrl(Uri.parse(credit.source)),
                          child: const Text('Foto original'),
                        ),
                        TextButton(
                          onPressed: () =>
                              launchUrl(Uri.parse(credit.licenseUrl)),
                          child: Text(credit.license),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    ),
  );
}
