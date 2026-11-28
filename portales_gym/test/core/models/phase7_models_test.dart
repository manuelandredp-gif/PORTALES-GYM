import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/gym_dashboard.dart';
import 'package:portales_gym/core/models/gym_notice.dart';
import 'package:portales_gym/core/models/progress.dart';

void main() {
  group('progreso', () {
    test('lee medidas y fotos, y rechaza valores no numéricos', () {
      final snapshot = ProgressSnapshot.fromJson({
        'measurements': [
          {'measured_on': '2026-11-01', 'waist_cm': 81.25, 'arm_cm': 34},
        ],
        'photos': [
          {'id': 'p1', 'taken_on': '2026-11-01', 'storage_path': 'g/m/a.png'},
        ],
        'photo_limit': 60,
      });
      expect(snapshot.measurements.single.values, {
        MeasurementKind.waist: 81.25,
        MeasurementKind.arm: 34.0,
      });
      expect(snapshot.photoLimitReached, isFalse);
      expect(
        () => BodyMeasurement.fromJson({
          'measured_on': '2026-11-01',
          'waist_cm': '80',
        }),
        throwsFormatException,
      );
    });

    test('valida rango y decimales como el servidor', () {
      expect(MeasurementKind.waist.validate(80.5), isNull);
      expect(MeasurementKind.waist.validate(20), contains('entre 40 y 250'));
      expect(MeasurementKind.arm.validate(30.123), contains('dos decimales'));
      expect(MeasurementKind.bodyFat.validate(double.nan), isNotNull);
    });
  });

  group('avisos', () {
    final json = {
      'id': 'n1',
      'type': 'clase',
      'title': 'Movilidad',
      'body': null,
      'image_url': 'http://inseguro.test/a.png',
      'publish_at': '2026-11-01T10:00:00Z',
      'starts_at': '2026-11-03T12:00:00Z',
      'ends_at': null,
      'read_at': null,
    };

    test('ignora banners que no son https y conserva el estado leído', () {
      final notice = GymNotice.fromJson(json);
      expect(notice.imageUrl, isNull);
      expect(notice.isRead, isFalse);
      final read = notice.markedRead(DateTime.utc(2026, 11, 2));
      expect(read.isRead, isTrue);
      expect(GymNotice.fromJson(read.toJson()).readAt, read.readAt);
      expect(
        () => GymNotice.fromJson({...json, 'type': 'promo'}),
        throwsFormatException,
      );
    });

    test('tasa de lectura del MVP y audiencia desconocida', () {
      final row = AdminNotice.fromJson({
        ...json,
        'status': 'publicado',
        'segment': 'vip',
        'reads': 2,
        'reach': 3,
      });
      expect(row.readRatePct, 67);
      expect(row.segment, isNull);
      expect(
        AdminNotice.fromJson({
          ...json,
          'status': 'borrador',
          'segment': 'en_riesgo',
          'reads': 0,
          'reach': 0,
        }).readRatePct,
        0,
      );
    });

    test('el borrador valida antes de enviar y serializa la audiencia', () {
      final start = DateTime.utc(2026, 11, 3, 12);
      expect(
        const NoticeDraft(
          type: NoticeType.evento,
          title: 'Ok',
          segment: NoticeSegment.todos,
        ).problems(),
        [
          'El título debe tener entre 3 y 120 caracteres.',
          'Indica cuándo empieza.',
        ],
      );
      final draft = NoticeDraft(
        type: NoticeType.clase,
        title: '  Clase de movilidad ',
        segment: NoticeSegment.enRiesgo,
        startsAt: start,
        endsAt: start.subtract(const Duration(hours: 1)),
      );
      expect(draft.problems(), [
        'El fin debe ser posterior al inicio (máximo 31 días).',
      ]);
      final ok = NoticeDraft(
        type: NoticeType.aviso,
        title: 'Horario feriado',
        segment: NoticeSegment.enRiesgo,
        imageUrl: ' ',
      );
      expect(ok.problems(), isEmpty);
      expect(ok.toJson(), containsPair('segment', 'en_riesgo'));
      expect(ok.toJson()['image_url'], isNull);
      expect(ok.toJson().containsKey('publish_at'), isFalse);
    });
  });

  group('dashboard', () {
    Map<String, dynamic> rules(String status, {bool isDefault = false}) => {
      'high_days': 10,
      'medium_days': 5,
      'high_adherence_pct': 50,
      'medium_adherence_pct': 70,
      'window_days': 28,
      'status': status,
      'is_default': isDefault,
    };

    test('las reglas por defecto nunca se presentan como validadas', () {
      final r = RetentionRules.fromJson(
        rules('pendiente_validacion', isDefault: true),
      );
      expect(r.validatedByOwner, isFalse);
      expect(r.statusLabel, 'Pendientes de validación del dueño');
      expect(
        RetentionRules.fromJson(rules('validada_por_dueno')).statusLabel,
        'Validadas por el dueño',
      );
    });

    test('valida umbrales con las mismas reglas que la tabla', () {
      RetentionRules make(int high, int medium, int hAdh, int mAdh, int w) =>
          RetentionRules(
            highDays: high,
            mediumDays: medium,
            highAdherencePct: hAdh,
            mediumAdherencePct: mAdh,
            windowDays: w,
            validatedByOwner: false,
            isDefault: false,
          );
      expect(make(10, 5, 50, 70, 28).problem(), isNull);
      expect(make(5, 5, 50, 70, 28).problem(), contains('días'));
      expect(make(10, 5, 70, 70, 28).problem(), contains('adherencia'));
      expect(make(10, 5, 50, 70, 30).problem(), contains('periodo'));
    });

    test('lee KPIs, asistencia, ocupación y riesgo', () {
      final d = GymDashboard.fromJson({
        'days': 7,
        'today': '2026-11-02',
        'rules': rules('pendiente_validacion'),
        'kpis': {
          'active_members': 6,
          'visits_today': 2,
          'avg_adherence_pct': null,
          'members_with_plan': 0,
          'risk_high': 1,
          'risk_medium': 1,
          'expiring_7_days': 0,
          'estimated_present_now': 1,
        },
        'attendance': [
          {'day': '2026-11-01', 'visits': 3, 'members': 2},
        ],
        'occupancy': [
          {'weekday': 1, 'hour': 7, 'avg_arrivals': 2.5, 'level': 'baja'},
        ],
        'at_risk': [
          {
            'member_id': 'm1',
            'full_name': 'R2',
            'member_code': null,
            'last_visit': null,
            'days_since': 12,
            'visits': 0,
            'planned': null,
            'adherence_pct': null,
            'level': 'alto',
          },
        ],
      });
      expect(d.kpis.avgAdherencePct, isNull);
      expect(d.atRisk.single.level, RiskLevel.alto);
      expect(d.occupancy.single.avgArrivals, 2.5);
    });
  });
}
