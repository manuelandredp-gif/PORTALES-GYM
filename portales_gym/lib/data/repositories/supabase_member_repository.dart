import 'dart:async';

import 'package:clock/clock.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/member_context.dart';
import '../../core/models/onboarding_draft.dart';
import '../../core/repositories/member_repository.dart';
import '../local/local_database.dart';
import '../gym_calendar.dart';

class SupabaseMemberRepository implements MemberRepository {
  SupabaseMemberRepository(this.client, this.database, this.clock);
  final SupabaseClient client;
  final LocalDatabase database;
  final Clock clock;
  bool _syncing = false;
  Future<void> _syncFinished = Future.value();
  bool _completing = false;
  String get _uid => client.auth.currentUser?.id ?? '';
  @override
  Future<void> synchronize() => syncDraft(_uid);

  @override
  Future<Result<MemberContext>> loadContext() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    // Con datos guardados, la pantalla de carga no espera 8 s con mala señal;
    // el servidor sigue validando la membresía en cada operación.
    final saved = await database
        .read(uid, 'context')
        .then((v) => v != null, onError: (_) => false);
    try {
      final context = await _fetchContext(uid)
          .timeout(Duration(seconds: saved ? 3 : 8));
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (!context.onboardingDone) {
        final previous = await database.read(uid, 'context');
        final draft = await database.read(uid, 'onboarding');
        if (_uid != uid) return const Fallo(SesionNecesaria());
        if (previous?['onboarding_done'] == true || draft?['step'] == 13) {
          await database.resetOnboarding(uid);
        }
      }
      await database.write(uid, 'context', context.toJson());
      return Exito(context);
    } on PostgrestException {
      return const Fallo(SesionNecesaria());
    } catch (_) {
      final cached = await database.read(uid, 'context');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return cached == null
          ? const Fallo(SinConexion())
          : Exito(MemberContext.fromJson(cached));
    }
  }

  /// Las consultas independientes no añaden viajes de red consecutivos.
  /// No escribe caché: una respuesta posterior al timeout debe descartarse.
  Future<MemberContext> _fetchContext(String uid) async {
    final responses = await Future.wait<Object>([
      client
          .from('profiles')
          .select()
          .eq('id', uid)
          .isFilter('deleted_at', null)
          .single(),
      client
          .from('memberships')
          .select()
          .eq('member_id', uid)
          .order('ends_on', ascending: false)
          .limit(20),
    ]);
    final profile = responses[0] as Map<String, dynamic>;
    final memberships = responses[1] as List<Map<String, dynamic>>;
    final gym = await client
        .from('gyms')
        .select('name,slug,timezone')
        .eq('id', profile['gym_id'] as String)
        .eq('active', true)
        .single();
    return MemberContext.fromJson({
      ...profile,
      'gym': gym,
      'membership': _currentMembership(memberships, gym['timezone'] as String),
    });
  }

  @override
  Future<Result<void>> acceptHealthConsent() =>
      _remote('accept_health_consent', {});
  Map<String, dynamic>? _currentMembership(
    List<Map<String, dynamic>> memberships,
    String timezone,
  ) {
    final now = gymToday(clock, timezone: timezone);
    final today = DateTime(now.year, now.month, now.day);
    for (final membership in memberships) {
      final start = DateTime.parse(membership['starts_on']);
      final end = DateTime.parse(membership['ends_on']);
      if (['activa', 'por_vencer'].contains(membership['status']) &&
          !start.isAfter(today) &&
          !end.isBefore(today)) {
        return membership;
      }
    }
    return memberships.firstOrNull;
  }

  @override
  Future<Result<OnboardingDraft>> loadDraft() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final local = await database.read(uid, 'onboarding');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      // El borrador local conserva lo aún no sincronizado; nunca se pisa con red.
      if (local != null) {
        unawaited(syncDraft(uid));
        return Exito(OnboardingDraft.fromJson(local));
      }
      final row = await client
          .from('onboarding_drafts')
          .select('step,answers')
          .eq('member_id', uid)
          .maybeSingle();
      final draft = row == null
          ? OnboardingDraft()
          : OnboardingDraft.fromJson(row);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      await database.write(uid, 'onboarding', draft.toJson());
      return Exito(draft);
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<void>> saveDraft(OnboardingDraft draft) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      await database.enqueue(
        uid,
        'onboarding',
        'draft',
        {'p_member': uid, 'p_answers': draft.answers, 'p_step': draft.step},
        cacheKey: 'onboarding',
        cached: draft.toJson(),
      );
      unawaited(syncDraft(uid));
      return Result.ok();
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  Future<void> syncDraft(String uid) {
    if (_uid != uid || _syncing || _completing) return _syncFinished;
    _syncFinished = _drainDraft(uid);
    return _syncFinished;
  }

  Future<void> _drainDraft(String uid) async {
    _syncing = true;
    try {
      while (_uid == uid) {
        final items = (await database.pending(uid))
            .where((item) => item.kind == 'draft')
            .toList();
        if (items.isEmpty) return;
        for (final item in items) {
          if (item.kind != 'draft' || _uid != uid) continue;
          try {
            await client
                .rpc('save_onboarding_draft', params: item.payload)
                .timeout(const Duration(seconds: 8));
            if (_uid == uid) {
              await database.acknowledge(uid, item.id, expected: item.payload);
            }
          } catch (_) {
            return; // Permanece en la cola durable; se reintenta en la próxima carga.
          }
        }
      }
    } catch (_) {
      // SQLite/red no deben producir un error sin manejar en el guardado asíncrono.
    } finally {
      _syncing = false;
    }
  }

  @override
  Future<Result<void>> completeOnboarding(OnboardingDraft draft) async {
    final uid = _uid;
    final error = draft.validateAll();
    if (error != null) return Fallo(DatosInvalidos(error));
    _completing = true;
    try {
      await _syncFinished;
      final result = await _remote('complete_onboarding', {
        'p_answers': draft.serverAnswers,
      });
      if (result.esExito) {
        await database.invalidateNutritionForMember(uid, weightsChanged: true);
        await database.write(uid, 'onboarding', draft.atStep(13).toJson());
        await database.acknowledge(uid, 'onboarding');
      }
      return result;
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    } finally {
      _completing = false;
    }
  }

  @override
  Future<Result<void>> updateProfile({
    required String name,
    required String phone,
  }) async {
    if (name.trim().length < 2 || name.length > 120 || phone.length > 30) {
      return const Fallo(DatosInvalidos('Revisa el nombre y el teléfono.'));
    }
    return _remote('update_my_profile', {
      'p_name': name.trim(),
      'p_phone': phone.trim(),
    });
  }

  Future<Result<void>> _remote(
    String function,
    Map<String, Object?> params,
  ) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      await client
          .rpc(function, params: {...params, 'p_member': uid})
          .timeout(const Duration(seconds: 15));
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } on PostgrestException catch (error) {
      if (MembresiaNoVigente.matches(error.code, error.message)) {
        return const Fallo(MembresiaNoVigente());
      }
      return Fallo(
        DatosInvalidos(
          error.code == 'PGRST202'
              ? 'Este servicio todavía no está habilitado en tu gimnasio. Contacta con la administración.'
              : error.code == '42501'
              ? 'No tienes permiso para esta operación.'
              // Los 22023 del servidor ya dicen qué corregir.
              : error.code == '22023' && error.message.isNotEmpty
              ? error.message
              : 'No se pudo guardar. Revisa los datos o inténtalo de nuevo.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }
}
