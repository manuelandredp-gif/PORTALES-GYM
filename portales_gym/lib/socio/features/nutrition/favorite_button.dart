import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'nutrition_extras.dart';

class FavoriteButton extends ConsumerStatefulWidget {
  const FavoriteButton({super.key, required this.recipeId});
  final String recipeId;
  @override
  ConsumerState<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends ConsumerState<FavoriteButton> {
  bool _saving = false;
  Future<void> _toggle(bool current) async {
    final repo = ref.read(nutritionExtrasRepositoryProvider);
    if (repo == null) return;
    setState(() => _saving = true);
    final result = await repo.favorite(widget.recipeId, !current);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.esExito) {
      ref.invalidate(recipeFavoritesProvider);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.falloOnull!.mensaje)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(recipeFavoritesProvider);
    final selected = favorites.value?.contains(widget.recipeId) == true;
    return IconButton(
      tooltip: selected ? 'Quitar de favoritas' : 'Guardar receta favorita',
      onPressed: _saving || !favorites.hasValue
          ? null
          : () => _toggle(selected),
      icon: Icon(selected ? Icons.favorite : Icons.favorite_border),
    );
  }
}
