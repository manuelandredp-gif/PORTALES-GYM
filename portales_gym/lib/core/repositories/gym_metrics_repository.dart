import '../errors/result.dart';
import '../models/gym_dashboard.dart';

/// Métricas reales del gimnasio del staff con sesión (calculadas en SQL).
abstract interface class GymMetricsRepository {
  /// [days] admitidos por el servidor: 7, 14, 28, 56 o 90.
  Future<Result<GymDashboard>> dashboard(int days);

  /// Guarda reglas propuestas; quedan pendientes de validación del dueño.
  Future<Result<RetentionRules>> saveRules(RetentionRules rules);

  /// Solo el rol owner; el servidor rechaza a cualquier otro.
  Future<Result<RetentionRules>> validateRulesAsOwner();
}
