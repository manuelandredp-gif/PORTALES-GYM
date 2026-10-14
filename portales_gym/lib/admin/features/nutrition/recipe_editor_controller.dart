import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/repositories/recipe_editing_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';

class RecipeEditorState {
  const RecipeEditorState({
    this.data,
    this.loading = true,
    this.saving = false,
    this.error,
  });
  final Map<String, dynamic>? data;
  final bool loading, saving;
  final String? error;
}

class RecipeEditorController extends Notifier<RecipeEditorState> {
  RecipeEditorController(this.id);
  final String id;
  @override
  RecipeEditorState build() {
    final uid = ref.watch(identidadSesionProvider).value;
    Future.microtask(() => load(uid));
    return const RecipeEditorState();
  }

  RecipeEditingRepository? get _repo {
    final repo = ref.read(adminNutritionRepositoryProvider);
    return repo is RecipeEditingRepository
        ? repo as RecipeEditingRepository
        : null;
  }

  Future<void> load(String? uid) async {
    if (!ref.mounted) return;
    final repo = _repo;
    if (repo == null || uid == null) {
      state = const RecipeEditorState(
        loading: false,
        error: 'El editor no está disponible en esta sesión.',
      );
      return;
    }
    final result = await repo.editor(id.isEmpty ? null : id);
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) return;
    state = RecipeEditorState(
      data: result.valorOnull,
      loading: false,
      error: result.falloOnull?.mensaje,
    );
  }

  Future<bool> save(String? recipeId, Map<String, Object?> data) async {
    final repo = _repo;
    final uid = ref.read(identidadSesionProvider).value;
    if (repo == null || uid == null || state.saving) return false;
    state = RecipeEditorState(data: state.data, loading: false, saving: true);
    final result = await repo.saveRecipe(recipeId, data);
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      return false;
    }
    state = RecipeEditorState(
      data: state.data,
      loading: false,
      error: result.falloOnull?.mensaje,
    );
    return result.esExito;
  }
}

final recipeEditorProvider = NotifierProvider.autoDispose
    .family<RecipeEditorController, RecipeEditorState, String>(
      RecipeEditorController.new,
    );
