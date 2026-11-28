typedef RecipeCatalogBatch = ({int total, List<Map<String, dynamic>> rows});

/// Bounded reads of our authenticated backend, never of an external publisher.
/// A changing session or inconsistent pagination cannot publish a partial cache.
class RecipeCatalogLoader {
  const RecipeCatalogLoader({
    required this.fetch,
    required this.isCurrentSession,
    this.pageSize = 50,
  });
  final int pageSize;
  final Future<RecipeCatalogBatch> Function(int page) fetch;
  final bool Function() isCurrentSession;

  Future<List<Map<String, dynamic>>> load() async {
    final first = await fetch(0);
    if (!isCurrentSession()) throw StateError('Session changed');
    if (first.total < 0 || first.total > 5000) {
      throw const FormatException('Unsupported catalog size');
    }
    final rows = [...first.rows];
    final pages = (first.total + pageSize - 1) ~/ pageSize;
    for (var start = 1; start < pages; start += 4) {
      if (!isCurrentSession()) throw StateError('Session changed');
      final end = (start + 4).clamp(start, pages);
      final batches = await Future.wait([
        for (var page = start; page < end; page++) fetch(page),
      ]);
      if (!isCurrentSession()) throw StateError('Session changed');
      for (final batch in batches) {
        if (batch.total != first.total) {
          throw const FormatException('Catalog changed during pagination');
        }
        rows.addAll(batch.rows);
      }
    }
    final ids = rows.map((row) => row['id']).toSet();
    if (rows.length != first.total ||
        ids.length != rows.length ||
        ids.any((id) => id is! String || id.isEmpty)) {
      throw const FormatException('Incomplete or duplicated catalog');
    }
    return rows;
  }
}
