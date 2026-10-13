import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/routing/member_redirect.dart';
import 'package:portales_gym/socio/features/machines/machine_screens.dart';

void main() {
  test(
    'La foto real del perfil se conserva en caché y no se crea si falta',
    () {
      final context = MemberContext.fromJson({
        'id': 'a',
        'gym_id': 'g',
        'avatar_url': 'https://gym.example/avatar-a.jpg',
      });
      expect(
        MemberContext.fromJson(context.toJson()).avatarUrl,
        context.avatarUrl,
      );
      expect(
        MemberContext.fromJson({'id': 'b', 'gym_id': 'g'}).avatarUrl,
        isNull,
      );
    },
  );
  test('Normaliza coma decimal y conserva edad/días como enteros para SQL', () {
    final draft = OnboardingDraft(
      answers: {
        'weight_kg': '80,5',
        'height_cm': '180',
        'age': '30',
        'days_per_week': '3',
      },
    );
    expect(draft.serverAnswers['weight_kg'], 80.5);
    expect(draft.serverAnswers['age'], isA<int>());
    expect(draft.serverAnswers['days_per_week'], isA<int>());
  });
  const member = MemberContext(
    id: 'a',
    gymId: 'g',
    name: 'Ana',
    email: '',
    role: 'socio',
    healthConsent: true,
    onboardingDone: true,
  );
  test('Las pestañas privadas exigen membresía y los QR son públicos', () {
    final today = DateTime(2026, 10, 12);
    String? go(
      String path, {
      bool signedIn = true,
      MemberContext? context = member,
    }) => memberRedirect(
      path: path,
      connected: true,
      signedIn: signedIn,
      member: context,
      today: today,
    );
    expect(go('/nutricion'), '/membresia-vencida');
    expect(go('/m/GYM-001', signedIn: false), isNull);
    expect(go('/escanear', signedIn: false), isNull);
    expect(go('/entrada/portales', signedIn: false), '/login');
    expect(go('/rutinas', signedIn: false), '/login');
  });
  test('Un QR nunca abre rutas arbitrarias', () {
    expect(qrLocation('GYM-001'), '/m/GYM-001');
    expect(qrLocation('https://gym.example/m/PORTALES-003'), '/m/PORTALES-003');
    expect(
      qrLocation('https://gym.example/entrada/portales'),
      '/entrada/portales',
    );
    expect(qrLocation('https://attacker.example/login'), isNull);
    expect(qrLocation('javascript:alert(1)'), isNull);
    expect(qrLocation('/m/../../perfil'), isNull);
  });
  test('Cambio de cuenta: no se usan datos del socio de otra sesión', () {
    // Perfil cargado de 'a'. Si la sesión actual es de 'a', se usa.
    expect(
      memberForSession(loaded: member, hasError: false, sessionUserId: 'a')?.id,
      'a',
    );
    // Si la sesión cambió a 'otro', el perfil en caché NO se usa (→ null).
    expect(
      memberForSession(loaded: member, hasError: false, sessionUserId: 'otro'),
      isNull,
    );
    // Sin sesión o con error, tampoco se usa.
    expect(
      memberForSession(loaded: member, hasError: false, sessionUserId: null),
      isNull,
    );
    expect(
      memberForSession(loaded: member, hasError: true, sessionUserId: 'a'),
      isNull,
    );
  });
  test('El cuestionario rechaza infinitos y edad fraccionaria', () {
    for (final value in ['NaN', 'Infinity', '-Infinity', '0', '19']) {
      expect(
        OnboardingDraft(answers: {'weight_kg': value}).validateStep(2),
        isNotNull,
      );
    }
    expect(
      OnboardingDraft(
        answers: {
          'weight_kg': 80,
          'height_cm': 180,
          'age': 30.5,
          'sex': 'masculino',
        },
      ).validateStep(2),
      isNotNull,
    );
  });
}
