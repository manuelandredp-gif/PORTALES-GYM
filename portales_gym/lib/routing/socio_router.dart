import 'package:flutter/material.dart';

import '../socio/features/nutrition/pantry_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/feature_providers.dart';
import '../data/providers.dart';
import '../data/supabase/supabase_init.dart';
import '../socio/member_shell.dart';
import '../socio/features/access/access_screens.dart';
import '../socio/features/access/welcome_screen.dart';
import '../socio/features/auth/presentation/login_screen.dart';
import '../socio/features/auth/presentation/recuperar_clave_screen.dart';
import '../socio/features/auth/presentation/nueva_clave_screen.dart';
import '../socio/features/home/presentation/home_screen.dart';
import '../socio/features/home/presentation/home_dashboard_preferences_screen.dart';
import '../socio/features/machines/machine_screens.dart';
import '../socio/features/machines/machine_guide_screen.dart';
import '../socio/features/machines/machine_training_screen.dart';
import '../socio/features/nutrition/nutrition_screen.dart';
import '../socio/features/nutrition/recipe_catalog_screen.dart';
import '../socio/features/onboarding/presentation/onboarding_screen.dart';
import '../socio/features/profile/profile_screen.dart';
import '../socio/features/profile/member_card_screen.dart';
import '../socio/features/attendance/attendance_screen.dart';
import '../socio/features/achievements/achievements_screen.dart';
import '../socio/features/training/training_screens.dart';
import '../socio/features/training/workout_screen.dart';
import '../socio/features/training/exercise_detail_screen.dart';
import '../socio/features/training/exercise_library_screen.dart';
import '../socio/features/training/exercise_reference_screen.dart';
import '../socio/features/training/history_screen.dart';
import '../socio/features/training/programs_screen.dart';
import '../socio/features/training/training_calendar_screen.dart';
import '../socio/features/notices/notice_detail_screen.dart';
import '../socio/features/notices/notices_screen.dart';
import '../socio/features/profile/delete_account_screen.dart';
import 'member_redirect.dart';
import '../shared/licenses/app_licenses_page.dart';
import '../shared/privacy/privacy_screen.dart';
import '../socio/features/notifications/notification_settings_screen.dart';

class RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final socioRouterProvider = Provider<GoRouter>((ref) {
  String? pendingInitial;
  String? returnTo;
  final refresh = RouterRefresh();
  ref.listen(estadoConexionProvider, (_, _) => refresh.refresh());
  ref.listen(sesionProvider, (_, _) => refresh.refresh());
  ref.listen(identidadSesionProvider, (_, _) => refresh.refresh());
  ref.listen(memberContextProvider, (_, _) => refresh.refresh());
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final connection = ref.read(estadoConexionProvider).value;
      final ready =
          connection == EstadoConexion.conectado ||
          connection == EstadoConexion.sinRespuesta;
      final path = state.uri.path;
      // Bundled legal notices must remain readable before SDK initialization,
      // without a session and without being remembered as a private return URL.
      if (path == '/licencias' || path == '/informacion') return null;
      if (!ready) {
        if (path != '/') pendingInitial ??= state.uri.toString();
        return path == '/' ? null : '/';
      }
      if (path == '/' && pendingInitial != null) {
        final target = pendingInitial;
        pendingInitial = null;
        return target;
      }
      final memberState = ref.read(memberContextProvider);
      final member = memberForSession(
        loaded: memberState.value,
        hasError: memberState.hasError,
        sessionUserId: ref.read(authRepositoryProvider).userId,
      );
      final today = gymToday(
        ref.read(clockProvider),
        timezone: member?.gymTimezone ?? 'America/Lima',
      );
      final redirect = memberRedirect(
        path: state.uri.path,
        connected: ready,
        signedIn: ref.read(sesionProvider).value ?? false,
        member: member,
        today: today,
      );
      const gates = [
        '/',
        '/login',
        '/cargando',
        '/onboarding',
        '/consentimiento',
        '/membresia-vencida',
        '/nueva-clave',
        '/recuperar',
      ];
      if (redirect != null && !gates.contains(path)) {
        returnTo ??= state.uri.toString();
      }
      if ((redirect == '/inicio' || path == '/inicio') &&
          ref.read(sesionProvider).value == true &&
          returnTo != null &&
          member != null &&
          member.hasAccess(today) &&
          member.healthConsent &&
          member.onboardingDone) {
        final target = returnTo;
        returnTo = null;
        if (target != state.uri.toString()) return target;
      }
      return redirect;
    },
    routes: [
      GoRoute(
        path: '/preferencias',
        builder: (_, _) => const OnboardingScreen(editing: true),
      ),
      GoRoute(path: '/despensa', builder: (_, _) => const PantryScreen()),
      GoRoute(path: '/', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/licencias', builder: (_, _) => const AppLicensesPage()),
      GoRoute(path: '/informacion', builder: (_, _) => const PrivacyScreen()),
      GoRoute(
        path: '/notificaciones',
        builder: (_, _) => const NotificationSettingsScreen(),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/recuperar',
        builder: (_, _) => const RecuperarClaveScreen(),
      ),
      GoRoute(
        path: '/nueva-clave',
        builder: (_, _) => const NuevaClaveScreen(),
      ),
      GoRoute(
        path: '/cargando',
        builder: (_, _) => const AccessLoadingScreen(),
      ),
      GoRoute(
        path: '/consentimiento',
        builder: (_, _) => const HealthConsentScreen(),
      ),
      GoRoute(
        path: '/membresia-vencida',
        builder: (_, _) => const MembershipExpiredScreen(),
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/inicio/personalizar',
        builder: (_, _) => const HomeDashboardPreferencesScreen(),
      ),
      GoRoute(
        path: '/maquinas',
        builder: (_, _) => const MachineLookupScreen(),
      ),
      GoRoute(
        path: '/maquinas/guias/:code',
        builder: (_, s) => MachineGuideScreen(code: s.pathParameters['code']!),
      ),
      GoRoute(path: '/escanear', builder: (_, _) => const QrScannerScreen()),
      GoRoute(
        path: '/m/:code/entrenar',
        builder: (_, s) =>
            MachineTrainingScreen(code: s.pathParameters['code']!),
      ),
      GoRoute(
        path: '/m/:code',
        builder: (_, s) => MachineScreen(code: s.pathParameters['code']!),
      ),
      GoRoute(
        path: '/entrada/:slug',
        builder: (_, s) => CheckInScreen(
          slug: s.pathParameters['slug']!,
          code: s.uri.queryParameters['c'],
        ),
      ),
      GoRoute(path: '/recetas', builder: (_, _) => const RecipeCatalogScreen()),
      GoRoute(
        path: '/recetas/:id',
        builder: (_, s) =>
            RecipeDetailScreen(recipeId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/nutricion/comida/:id',
        builder: (_, s) => MealDetailScreen(
          mealId: s.pathParameters['id']!,
          date: DateTime.tryParse(s.uri.queryParameters['date'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/ejercicios',
        builder: (_, _) => const ExerciseLibraryScreen(),
      ),
      GoRoute(
        path: '/ejercicios/:id',
        builder: (_, s) =>
            ExerciseReferenceScreen(exerciseId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/rutinas/dia/:id',
        builder: (_, s) => TrainingDayScreen(dayId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/rutinas/ejercicio/:dayId',
        builder: (_, s) => ExerciseDetailScreen(
          dayId: s.pathParameters['dayId']!,
          exerciseId: s.uri.queryParameters['eid'] ?? '',
        ),
      ),
      GoRoute(
        path: '/rutinas/sesion/:id',
        builder: (_, s) => WorkoutScreen(
          dayId: s.pathParameters['id']!,
          exerciseId: s.uri.queryParameters['ejercicio'],
          startOnOpen: s.uri.queryParameters['start'] == '1',
        ),
      ),
      GoRoute(
        path: '/rutinas/calendario',
        builder: (_, _) => const TrainingCalendarScreen(),
      ),
      GoRoute(
        path: '/rutinas/sesiones',
        builder: (_, _) => const RecentTrainingSessionsScreen(),
      ),
      GoRoute(path: '/programas', builder: (_, _) => const ProgramsScreen()),
      GoRoute(path: '/records', builder: (_, _) => const RecordsScreen()),
      GoRoute(path: '/asistencia', builder: (_, _) => const AttendanceScreen()),
      GoRoute(path: '/tarjeta', builder: (_, _) => const MemberCardScreen()),
      GoRoute(path: '/avisos', builder: (_, _) => const NoticesScreen()),
      GoRoute(
        path: '/avisos/:id',
        builder: (_, s) =>
            NoticeDetailScreen(noticeId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/perfil/eliminar',
        builder: (_, _) => const DeleteAccountScreen(),
      ),
      memberShellRoute(),
    ],
    errorBuilder: (_, _) => const Scaffold(
      body: Center(child: Text('Este enlace no está disponible.')),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// Ramas en el orden de [MemberBranch].
StatefulShellRoute memberShellRoute() => StatefulShellRoute.indexedStack(
  builder: (_, _, shell) => MemberShell(navigation: shell),
  branches: [
    for (final (path, screen) in const <(String, Widget)>[
      ('/inicio', HomeScreen()),
      ('/logros', AchievementsScreen()),
      ('/rutinas', RoutinesScreen()),
      ('/perfil', ProfileScreen()),
      ('/nutricion', NutritionScreen()),
      ('/progreso', HistoryScreen()),
    ])
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, _) => screen)],
      ),
  ],
);
