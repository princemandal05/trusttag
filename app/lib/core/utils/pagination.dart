/// Cursor-based pagination models aligned with `functions/src/infra/pagination.ts`.
class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.nextCursor,
    required this.hasMore,
    required this.limit,
  });

  final List<T> items;
  final String? nextCursor;
  final bool hasMore;
  final int limit;
}

class AppPagination {
  const AppPagination._();

  static const int defaultWalletPageSize = 6;
  static const int defaultApiPageSize = 20;
}

/// Pure cursor-based paginator over an ordered list.
/// Mirrors Firestore `limit(limit + 1)` + `startAfter(cursor)` semantics.
PaginatedResult<T> paginateItems<T>(
  List<T> orderedItems, {
  required String Function(T item) cursorOf,
  int limit = AppPagination.defaultApiPageSize,
  String? cursor,
}) {
  assert(limit > 0, 'limit must be positive');
  var startIndex = 0;
  if (cursor != null && cursor.isNotEmpty) {
    final idx = orderedItems.indexWhere((item) => cursorOf(item) == cursor);
    startIndex = idx >= 0 ? idx + 1 : 0;
  }

  final endIndex = (startIndex + limit + 1).clamp(0, orderedItems.length);
  final window = orderedItems.sublist(startIndex, endIndex);
  final hasMore = window.length > limit;
  final items = hasMore ? window.sublist(0, limit) : window;
  final nextCursor = hasMore && items.isNotEmpty ? cursorOf(items.last) : null;

  return PaginatedResult<T>(
    items: items,
    nextCursor: nextCursor,
    hasMore: hasMore,
    limit: limit,
  );
}
