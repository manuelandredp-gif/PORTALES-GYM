import 'package:flutter/material.dart';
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
import '../socio/features/machines/machine_screens.dart';
import '../socio/features/machines/machine_training_screen.dart';
import '../socio/features/nutrition/nutrition_screen.dart';
import '../socio/features/nutrition/recipe_catalog_screen.dart';
import '../socio/features/onboarding/presentation/onboarding_screen.dart';
import '../socio/features/profile/profile_screen.dart';
import '../socio/features/profile/member_card_screen.dart';
import '../socio/features/attendance/attendance_screen.dart';
import '../socio/features/training/training_screens.dart';
import '../socio/features/training/workout_screen.dart';
import '../socio/features/training/history_screen.dart';
import 'member_redirect.dart';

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
      GoRoute(path: '/', builder: (_, _) => const WelcomeScreen()),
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
        path: '/maquinas',
        builder: (_, _) => const MachineLookupScreen(),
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
        builder: (_, s) => CheckInScreen(slug: s.pathParameters['slug']!),
      ),
      GoRoute(path: '/recetas', builder: (_, _) => const RecipeCatalogScreen()),
      GoRoute(
        path: '/recetas/:id',
        builder: (_, s) =>
            RecipeDetailScreen(recipeId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/nutricion/comida/:id',
        builder: (_, s) => MealDetailScreen(mealId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/rutinas/dia/:id',
        builder: (_, s) => TrainingDayScreen(dayId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/rutinas/sesion/:id',
        builder: (_, s) => WorkoutScreen(
          dayId: s.pathParameters['id']!,
          exerciseId: s.uri.queryParameters['ejercicio'],
        ),
      ),
      GoRoute(path: '/records', builder: (_, _) => const RecordsScreen()),
      GoRoute(path: '/asistencia', builder: (_, _) => const AttendanceScreen()),
      GoRoute(path: '/tarjeta', builder: (_, _) => const MemberCardScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MemberShell(navigation: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/inicio', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rutinas',
                builder: (_, _) => const RoutinesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/nutricion',
                builder: (_, _) => const NutritionScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progreso',
                builder: (_, _) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/perfil',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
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
