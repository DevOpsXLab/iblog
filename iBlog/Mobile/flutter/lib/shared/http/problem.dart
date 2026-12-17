/// RFC 9457 problem details as the Go API writes them.
class ApiError implements Exception {
  ApiError(this.status, [Map<String, dynamic>? problem]) : problem = problem ?? const {};

  final int status;
  final Map<String, dynamic> problem;

  String? get code => problem['code'] as String?;
  int? get numericCode => (problem['numeric_code'] as num?)?.toInt();
  String? get requestId => problem['request_id'] as String?;
  String? get detail => problem['detail'] as String?;
  String? get title => problem['title'] as String?;

  bool get isConflict => status == 409;
  bool get isUnauthorized => status == 401;
  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;

  String get message {
    final d = detail;
    if (d != null && d.isNotEmpty) return d;
    final t = title;
    if (t != null && t.isNotEmpty) return t;
    return 'HTTP $status';
  }

  @override
  String toString() => message;
}

/// Response body did not match the expected contract.
class ContractError implements Exception {
  ContractError(this.path, this.cause);
  final String path;
  final Object cause;

  @override
  String toString() => 'Unexpected response from $path';
}

/// Human message for any thrown value.
String errorMessage(Object e) {
  if (e is ApiError) return e.requestId != null ? '${e.message} (request ${e.requestId})' : e.message;
  return e.toString().replaceFirst(RegExp(r'^(Exception|DioException[^:]*): '), '');
}
