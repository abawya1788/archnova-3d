import '../entities/admin_overview.dart';

/// Aggregated platform metrics for the admin dashboard.
///
/// `SupabaseAdminRepository` calls the `admin_overview()` RPC, which enforces
/// the admin role server-side; `MockAdminRepository` returns demo numbers.
abstract interface class AdminRepository {
  Future<AdminOverview> fetchOverview();
}
