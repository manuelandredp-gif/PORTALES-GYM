class WeightPoint {
  const WeightPoint(this.day, this.kg);
  final DateTime day;
  final double kg;
}

class WeightTrend {
  WeightTrend.fromRows(List<Map<String, dynamic>> rows) {
    final parsed = rows.map((r) {
      final value = r['weight_kg'];
      final date = DateTime.tryParse('${r['measured_on']}');
      if (value is! num ||
          !value.isFinite ||
          value < 20 ||
          value > 400 ||
          date == null) {
        throw const FormatException('Historial de peso inválido');
      }
      return WeightPoint(date, value.toDouble());
    }).toList()..sort((a, b) => a.day.compareTo(b.day));
    points = List.unmodifiable(parsed);
  }
  late final List<WeightPoint> points;
  double? get first => points.firstOrNull?.kg;
  double? get current => points.lastOrNull?.kg;
  double? get change => points.isEmpty ? null : current! - first!;
  double? progressTo(double? target) {
    if (points.isEmpty || target == null || !target.isFinite) return null;
    final distance = target - first!;
    if (distance.abs() < .001) return (current! - target).abs() < .05 ? 1 : 0;
    return ((current! - first!) / distance).clamp(0, 1);
  }
}
