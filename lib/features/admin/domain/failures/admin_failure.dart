/// A refusal from the admin data source, already phrased for the dashboard.
class AdminFailure implements Exception {
  const AdminFailure(this.message, {this.code});

  final String message;

  /// Postgres/PostgREST code or a local reason (`not_admin`, `missing_rpc`).
  final String? code;

  @override
  String toString() => 'AdminFailure(${code ?? 'unknown'}): $message';
}
