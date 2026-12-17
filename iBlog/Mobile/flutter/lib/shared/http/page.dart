/// Lenient JSON readers: Go encodes empty slices as null and omits zero values.
int asInt(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
double asDouble(Object? v) => v is num ? v.toDouble() : 0;
String asStr(Object? v, [String fallback = '']) => v is String ? v : fallback;
String? asStrOrNull(Object? v) => v is String ? v : null;
bool asBool(Object? v) => v == true;
Map<String, dynamic> asMap(Object? v) => v is Map<String, dynamic> ? v : const {};
List<T> asList<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    v is List ? v.whereType<Map<String, dynamic>>().map(f).toList() : <T>[];
List<String> asStrings(Object? v) => v is List ? v.whereType<String>().toList() : <String>[];

/// `{data: ...}` envelope payload.
Object? dataOf(Object? body) => body is Map ? body['data'] : null;

/// `{data: {...}}` parsed with `f`; throws when data is not an object.
T dataObj<T>(Object? body, T Function(Map<String, dynamic>) f) {
  final d = dataOf(body);
  if (d is! Map<String, dynamic>) throw const FormatException('missing data object');
  return f(d);
}

/// `{data: [...]}` parsed with `f`; null data is an empty list.
List<T> dataList<T>(Object? body, T Function(Map<String, dynamic>) f) => asList(dataOf(body), f);

class PageMeta {
  const PageMeta({this.page = 0, this.limit = 0, this.total = 0, this.hasMore = false, this.nextCursor});
  final int page;
  final int limit;
  final int total;
  final bool hasMore;
  final String? nextCursor;
}

/// A page of a list endpoint: `{data: T[], meta}`.
class Paged<T> {
  const Paged(this.items, this.meta);
  final List<T> items;
  final PageMeta meta;

  static Paged<T> parse<T>(Object? body, T Function(Map<String, dynamic>) f) {
    final items = asList(dataOf(body), f);
    final m = body is Map ? asMap(body['meta']) : const <String, dynamic>{};
    final cursor = asStr(m['next_cursor']);
    return Paged(
      items,
      PageMeta(
        page: asInt(m['page']),
        limit: asInt(m['limit']),
        total: m.containsKey('total') ? asInt(m['total']) : items.length,
        hasMore: asBool(m['has_more']),
        nextCursor: cursor.isEmpty ? null : cursor,
      ),
    );
  }
}

/// Paging request: cursor wins over page when the server returned one.
class PageRequest {
  const PageRequest({this.page, this.limit, this.cursor});
  final int? page;
  final int? limit;
  final String? cursor;

  Map<String, Object?> get query => {'page': page, 'limit': limit, 'cursor': cursor};
}

/// Next request after `meta`, or null at the end.
PageRequest? nextPageRequest(PageMeta meta, [int? limit]) {
  if (!meta.hasMore && meta.nextCursor == null) return null;
  if (meta.nextCursor != null) return PageRequest(cursor: meta.nextCursor, limit: limit);
  return PageRequest(page: (meta.page == 0 ? 1 : meta.page) + 1, limit: limit);
}
