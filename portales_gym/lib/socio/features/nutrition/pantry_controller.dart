import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/pantry.dart';
import '../../../data/providers.dart';
import 'nutrition_controller.dart';
import 'nutrition_extras.dart';

class PantryState {
  const PantryState(this.selection, {this.saving = false, this.error});
  final PantrySelection selection;
  final bool saving;
  final String? error;
}

class PantryController extends AsyncNotifier<PantryState> {
  String? _uid;
  @override
  Future<PantryState> build() async {
    _uid = await ref.watch(identidadSesionProvider.future);
    final uid = _uid;
    if (uid == null) throw const SesionNecesaria();
    final repo = ref.watch(nutritionExtrasRepositoryProvider);
    if (repo == null) {
      throw const DatosInvalidos('La despensa no está disponible.');
    }
    final result = await repo.loadPantry();
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      throw const SesionNecesaria();
    }
    if (result.falloOnull != null) throw result.falloOnull!;
    return PantryState(result.valorOnull!);
  }

  void toggle(String id, bool selected) {
    final current = state.value;
    if (current == null || current.saving) return;
    final ids = {...current.selection.foodIds};
    if (selected) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    state = AsyncData(
      PantryState(
        PantrySelection(foodIds: ids, strict: current.selection.strict),
      ),
    );
  }

  void strict(bool value) {
    final current = state.value;
    if (current == null || current.saving) return;
    state = AsyncData(
      PantryState(
        PantrySelection(foodIds: current.selection.foodIds, strict: value),
      ),
    );
  }

  Future<bool> save() async {
    final current = state.value;
    if (current == null || current.saving) return false;
    if (current.selection.strict && current.selection.foodIds.isEmpty) {
      state = AsyncData(
        PantryState(
          current.selection,
          error: 'Marca tus alimentos o desactiva el modo estricto.',
        ),
      );
      return false;
    }
    final repo = ref.read(nutritionExtrasRepositoryProvider);
    if (repo == null) return false;
    final uid = _uid;
    if (uid == null) return false;
    state = AsyncData(PantryState(current.selection, saving: true));
    final result = await repo.savePantry(current.selection);
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      return false;
    }
    state = AsyncData(
      PantryState(current.selection, error: result.falloOnull?.mensaje),
    );
    if (result.esExito) ref.invalidate(nutritionControllerProvider);
    return result.esExito;
  }
}

final pantryControllerProvider =
    AsyncNotifierProvider.autoDispose<PantryController, PantryState>(
      PantryController.new,
    );
