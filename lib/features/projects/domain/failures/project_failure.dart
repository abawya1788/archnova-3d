/// User-facing failure for project reads and writes.
class ProjectFailure implements Exception {
  const ProjectFailure(this.message, {this.code});

  final String message;

  /// Postgres/PostgREST error code when the backend produced the failure.
  final String? code;

  /// True when the schema has not been migrated yet — a Sprint 2 setup step
  /// rather than a bug in the app.
  bool get isSchemaMissing => code == '42P01' || code == 'PGRST205';

  bool get isNotAuthenticated => code == '28000' || code == 'PGRST301';

  @override
  String toString() => 'ProjectFailure($code): $message';

  /// Maps raw backend errors onto something a person can act on.
  static ProjectFailure fromCode(String? code, String? message) {
    switch (code) {
      case '42P01':
      case 'PGRST205':
        return ProjectFailure(
          'The backend schema is not ready. Run the Sprint 2 migration '
          '(supabase/migrations) and try again.',
          code: code,
        );
      case '28000':
      case 'PGRST301':
        return ProjectFailure(
          'Your session expired. Please sign in again.',
          code: code,
        );
      case '42501':
        return ProjectFailure(
          'You do not have permission to do that.',
          code: code,
        );
      case '23514':
      case '23502':
        return ProjectFailure(
          'The land boundary was rejected by the database. Check the '
          'dimensions and try again.',
          code: code,
        );
      default:
        return ProjectFailure(
          message?.isNotEmpty == true
              ? message!
              : 'Could not reach the ArchNova backend. Please try again.',
          code: code,
        );
    }
  }
}
