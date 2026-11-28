import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/gym_dashboard.dart';
import 'package:portales_gym/core/models/gym_notice.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/progress.dart';
import 'package:portales_gym/core/repositories/account_deletion_repository.dart';
import 'package:portales_gym/core/repositories/gym_metrics_repository.dart';
import 'package:portales_gym/core/repositories/notice_repository.dart';
import 'package:portales_gym/core/repositories/progress_repository.dart';

/// Socio de prueba del gimnasio `gym-a` (coincide con FakeAuthRepository).
const phase7Member = MemberContext(
  id: 'member-a',
  gymId: 'gym-a',
  name: 'Socio de prueba',
  email: 'socio@portales.test',
  role: 'socio',
  memberCode: 'PG-T1',
  healthConsent: true,
  onboardingDone: true,
);

/// Dobles en memoria de la Fase VII: registran llamadas y devuelven lo que
/// cada prueba configura. No tocan Supabase.
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({ProgressSnapshot? initial, this.loadFailure})
    : snapshot = initial ?? emptyProgress;
  ProgressSnapshot snapshot;
  Failure? loadFailure, nextFailure;
  final saved = <Map<MeasurementKind, double>>[];
  final deletedDays = <DateTime>[];
  final added = <Uint8List>[];
  final deletedPhotos = <ProgressPhoto>[];

  static const emptyProgress = ProgressSnapshot(
    measurements: [],
    photos: [],
    photoLimit: 60,
  );

  Result<ProgressSnapshot> _next() {
    final failure = nextFailure;
    nextFailure = null;
    return failure == null ? Exito(snapshot) : Fallo(failure);
  }

  @override
  Future<Result<ProgressSnapshot>> load() async =>
      loadFailure == null ? Exito(snapshot) : Fallo(loadFailure!);

  @override
  Future<Result<ProgressSnapshot>> saveMeasurement(
    DateTime day,
    Map<MeasurementKind, double> values,
  ) async {
    saved.add(values);
    final result = _next();
    if (result.esExito) {
      snapshot = ProgressSnapshot(
        measurements: [
          BodyMeasurement(measuredOn: day, values: values),
          ...snapshot.measurements.where((m) => m.measuredOn != day),
        ],
        photos: snapshot.photos,
        photoLimit: snapshot.photoLimit,
      );
      return Exito(snapshot);
    }
    return result;
  }

  @override
  Future<Result<ProgressSnapshot>> deleteMeasurement(DateTime day) async {
    deletedDays.add(day);
    return _next();
  }

  @override
  Future<Result<ProgressSnapshot>> addPhoto(
    Uint8List bytes,
    DateTime takenOn,
  ) async {
    added.add(bytes);
    return _next();
  }

  @override
  Future<Result<void>> deletePhoto(ProgressPhoto photo) async {
    deletedPhotos.add(photo);
    return _next();
  }

  /// Nunca devuelve una URL real: las pruebas no salen a la red.
  @override
  Future<Result<Map<String, String>>> photoUrls(
    List<ProgressPhoto> photos,
  ) async => const Fallo(SinConexion());
}

class FakeNoticeRepository implements NoticeRepository {
  FakeNoticeRepository(this.notices, {this.fromCache = false});
  List<GymNotice> notices;
  bool fromCache;
  Failure? listFailure, readFailure;
  final read = <String>[];

  @override
  Future<Result<({List<GymNotice> notices, bool fromCache})>>
  myNotices() async => listFailure == null
      ? Exito((notices: notices, fromCache: fromCache))
      : Fallo(listFailure!);

  @override
  Future<Result<DateTime>> markRead(String noticeId) async {
    read.add(noticeId);
    return readFailure == null
        ? Exito(DateTime.utc(2026, 11, 2, 15))
        : Fallo(readFailure!);
  }
}

class FakeAdminNoticeRepository implements AdminNoticeRepository {
  FakeAdminNoticeRepository(this.boardValue);
  AdminNoticeBoard boardValue;
  int boardCalls = 0;
  final saves = <(String?, NoticeDraft)>[];
  final archived = <String>[];
  Failure? saveFailure;

  @override
  Future<Result<AdminNoticeBoard>> board() async {
    boardCalls++;
    return Exito(boardValue);
  }

  @override
  Future<Result<String>> save(String? id, NoticeDraft draft) async {
    saves.add((id, draft));
    return saveFailure == null ? Exito(id ?? 'nuevo') : Fallo(saveFailure!);
  }

  @override
  Future<Result<void>> archive(String id) async {
    archived.add(id);
    return Result.ok();
  }
}

class FakeGymMetricsRepository implements GymMetricsRepository {
  FakeGymMetricsRepository(this.value);
  GymDashboard value;
  Failure? failure;
  final requestedDays = <int>[];
  final savedRules = <RetentionRules>[];
  int validations = 0;

  @override
  Future<Result<GymDashboard>> dashboard(int days) async {
    requestedDays.add(days);
    return failure == null ? Exito(value) : Fallo(failure!);
  }

  @override
  Future<Result<RetentionRules>> saveRules(RetentionRules rules) async {
    savedRules.add(rules);
    return Exito(rules);
  }

  @override
  Future<Result<RetentionRules>> validateRulesAsOwner() async {
    validations++;
    return Exito(value.rules);
  }
}

class FakeAccountDeletionRepository implements AccountDeletionRepository {
  Failure? failure;
  final confirmations = <String>[];
  final expected = <String>[];

  /// Si se asigna, la respuesta espera a que la prueba la complete.
  Completer<void>? hold;

  @override
  Future<Result<AccountDeletionReceipt>> deleteMyAccount(
    String confirmation, {
    required String expectedMemberId,
  }) async {
    confirmations.add(confirmation);
    expected.add(expectedMemberId);
    await hold?.future;
    return failure == null
        ? Exito(
            AccountDeletionReceipt(
              memberId: expectedMemberId,
              photosRemoved: 3,
            ),
          )
        : Fallo(failure!);
  }
}

GymNotice notice(
  String id,
  String title, {
  NoticeType type = NoticeType.aviso,
  bool read = false,
  DateTime? startsAt,
  String? body,
}) => GymNotice(
  id: id,
  type: type,
  title: title,
  body: body,
  publishAt: DateTime.utc(2026, 11, 1, 14),
  startsAt: startsAt,
  readAt: read ? DateTime.utc(2026, 11, 1, 15) : null,
);

GymDashboard dashboardFixture({
  bool validated = false,
  bool isDefault = true,
}) => GymDashboard.fromJson({
  'days': 28,
  'today': '2026-11-02',
  'rules': {
    'high_days': 10,
    'medium_days': 5,
    'high_adherence_pct': 50,
    'medium_adherence_pct': 70,
    'window_days': 28,
    'status': validated ? 'validada_por_dueno' : 'pendiente_validacion',
    'is_default': isDefault,
  },
  'kpis': {
    'active_members': 6,
    'visits_today': 2,
    'avg_adherence_pct': 63,
    'members_with_plan': 2,
    'risk_high': 2,
    'risk_medium': 1,
    'expiring_7_days': 1,
    'estimated_present_now': 1,
  },
  'attendance': [
    for (var i = 0; i < 28; i++)
      {
        'day': DateTime.utc(2026, 10, 6 + i).toIso8601String().substring(0, 10),
        'visits': i % 7 == 6 ? 0 : 3 + i % 4,
        'members': 2 + i % 3,
      },
  ],
  'occupancy': [
    for (final (d, h, n, l) in const [
      (1, 7, 12.5, 'baja'),
      (1, 18, 34.0, 'alta'),
      (3, 19, 52.5, 'pico'),
      (5, 7, 4.0, 'baja'),
    ])
      {'weekday': d, 'hour': h, 'avg_arrivals': n, 'level': l},
  ],
  'at_risk': [
    {
      'member_id': 'm2',
      'full_name': 'Socio de prueba sin visitas',
      'member_code': 'PG-T2',
      'last_visit': '2026-10-21',
      'days_since': 12,
      'visits': 1,
      'planned': null,
      'adherence_pct': null,
      'level': 'alto',
    },
    {
      'member_id': 'm3',
      'full_name': 'Socio de prueba constante a medias',
      'member_code': 'PG-T3',
      'last_visit': '2026-10-27',
      'days_since': 6,
      'visits': 7,
      'planned': 12,
      'adherence_pct': 58,
      'level': 'medio',
    },
  ],
});

/// Fija un teléfono pequeño (o grande) y la escala de texto.
void phoneView(WidgetTester tester, {double textScale = 1}) {
  tester.view.physicalSize = textScale > 1
      ? const Size(320, 568)
      : const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget previewApp({
  required List<Override> overrides,
  required Widget child,
  required ThemeData theme,
}) => ProviderScope(
  overrides: overrides,
  child: RepaintBoundary(
    key: const ValueKey('preview'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: child,
    ),
  ),
);

/// Recorre toda la página para construir cada elemento: un desborde en
/// cualquier parte hace fallar la prueba (FlutterError por overflow).
Future<void> scrollWholePage(WidgetTester tester) async {
  final scrollable = find.byType(Scrollable).first;
  for (var i = 0; i < 40; i++) {
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
}
